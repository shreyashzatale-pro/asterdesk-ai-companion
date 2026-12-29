package com.shreyash.astermobile;
import android.Manifest;
import android.content.*;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.media.AudioManager;
import android.os.*;
import android.speech.*;
import android.speech.tts.*;
import android.util.Base64;
import android.util.LruCache;
import org.json.*;
import java.util.*;
import java.util.concurrent.*;

final class Session {
    private static Session instance;
    static synchronized Session get(Context c){if(instance==null)instance=new Session(c.getApplicationContext());return instance;}
    final Context app;
    final Journal journal;
    final ExecutorService io=Executors.newSingleThreadExecutor();
    final Handler main=new Handler(Looper.getMainLooper());
    final CopyOnWriteArrayList<Runnable> observers=new CopyOnWriteArrayList<>();
    private final LruCache<String,Bitmap> art=new LruCache<String,Bitmap>(20*1024*1024){
        @Override protected int sizeOf(String k,Bitmap b){return b.getByteCount();}
    };
    volatile Link link;
    volatile boolean busy=false,syncing=false,connected=false,localMode=false,listening=false,speaking=false,handsFree=false;
    volatile String status="Not paired",character="Aster",reply="",subtitle="",emotion="calm";
    private long handsFreeDeadline=0;
    private TextToSpeech tts;
    private boolean ttsReady=false;
    private SpeechRecognizer recognizer;
    private boolean syncRequested=false;
    private Session(Context c){
        app=c;journal=new Journal(c);link=Link.load(c);
        character=c.getSharedPreferences("aster_private",0).getString("character","Aster");
        if(link!=null)status="Paired • waiting for Mac";
        main.post(()->{tts=new TextToSpeech(app,result->{ttsReady=result==TextToSpeech.SUCCESS;if(ttsReady)tts.setOnUtteranceProgressListener(new UtteranceProgressListener(){
            public void onStart(String id){main.post(()->{speaking=true;notifyChanged();});}
            public void onDone(String id){main.post(()->{speaking=false;notifyChanged();restartListening();});}
            public void onError(String id){onDone(id);}
        });});});
    }
    void notifyChanged(){main.post(()->{for(Runnable r:observers)r.run();});}
    void changeCharacter(String name){if(Arrays.asList("Aster","Nova","Mira","Lyra").contains(name)){character=name;app.getSharedPreferences("aster_private",0).edit().putString("character",name).apply();notifyChanged();}}
    Bitmap image(String pose){
        String key=character.toLowerCase(Locale.ROOT)+pose+".webp";
        Bitmap b=art.get(key);
        if(b!=null)return b;
        try(java.io.InputStream in=app.getAssets().open(key)){b=BitmapFactory.decodeStream(in);if(b!=null)art.put(key,b);return b;}
        catch(Exception e){return pose.isEmpty()?null:image("");}
    }
    void pair(String code){
        if(busy||syncing)return;
        busy=true;status="Pairing with Mac…";notifyChanged();
        io.execute(()->{
            try{
                Link candidate=Link.fromCode(code);
                JSONObject result=candidate.post("/v1/sync",journal.syncRequest(),7000);
                Link.save(app,code);link=candidate;journal.merge(result);
                syncRaw();status="Connected to Mac";connected=true;
            }catch(Exception e){status="Pairing failed: "+safe(e);connected=false;}
            finally{busy=false;notifyChanged();}
        });
    }
    void unpair(){
        if(busy||syncing)return;
        Link.forget(app);link=null;connected=false;status="Not paired";notifyChanged();
    }
    private static String safe(Exception e){
        String s=e.getMessage();
        if(s==null)return "Connection unavailable";
        return s.length()>140?s.substring(0,140):s;
    }
    private void syncRaw()throws Exception{
        if(link==null)throw new IllegalStateException("Not paired");
        boolean first=journal.generation().isEmpty();
        JSONObject response=link.post("/v1/sync",journal.syncRequest(),6500);
        journal.merge(response);
        if(first){journal.merge(link.post("/v1/sync",journal.syncRequest(),6500));}
        connected=true;
    }
    void sync(){
        if(busy||syncing||link==null||localMode)return;
        syncing=true;
        io.execute(()->{
            try{syncRaw();status=localMode?"Offline-only mode":"Memory synced • Mac connected";}
            catch(Exception e){connected=false;status="Mac unavailable • phone memory kept";}
            finally{syncing=false;notifyChanged();}
        });
    }
    void clearHistory(){
        if(busy||syncing)return;
        busy=true;notifyChanged();
        io.execute(()->{
            try{
                if(link!=null){
                    JSONObject result=link.post("/v1/clear",new JSONObject().put("confirm","DELETE SHARED HISTORY"),6500);
                    journal.merge(result);connected=true;
                }else journal.clearLocal();
                reply="";subtitle="";status="Shared history cleared";
            }catch(Exception e){status="Could not clear Mac history; reconnect and try again";}
            finally{busy=false;notifyChanged();}
        });
    }
    void send(String text){
        text=text==null?"":text.trim();
        if(text.isEmpty()||busy||text.length()>8000)return;
        final String q=text;
        final String id=journal.newID();
        busy=true;status="Thinking…";emotion="thinking";subtitle="";notifyChanged();
        stopRecognizer();
        io.execute(()->{
            String response="",lang="en",mood="calm",sub="";
            try{
                boolean useMac=link!=null&&!localMode;
                boolean recorded=false;
                if(useMac){
                    try{
                        syncRaw();
                        journal.record(id,"user",q,true);recorded=true;
                        JSONObject req=new JSONObject().put("id",id).put("text",q).put("character",character).put("generation",journal.generation());
                        if(screenRelated(q)){
                            byte[] frame=OverlayService.recentFrame();
                            if(frame!=null)req.put("image",Base64.encodeToString(frame,Base64.NO_WRAP));
                            else if(q.toLowerCase(Locale.ROOT).contains("screen")){
                                throw new IllegalStateException("Screen awareness is not active; enable it from the app.");
                            }
                        }
                        JSONObject result=link.post("/v1/chat",req,195000);
                        journal.merge(result);journal.acknowledged(id);
                        JSONObject a=result.getJSONObject("answer");
                        response=a.optString("reply","No answer.");lang=a.optString("language","en");mood=a.optString("emotion","calm");sub=a.optString("subtitle","");
                        connected=true;status="Mac AI • shared memory";
                    }catch(Exception e){
                        connected=false;status="Local fallback • memory queued";
                        if(!recorded)journal.record(id,"user",q,true);
                        String message=safe(e);
                        response=message.contains("Screen awareness")?message:offline(q);
                        journal.record(journal.newID(),"assistant",response,true);
                    }
                }else{
                    journal.record(id,"user",q,true);response=offline(q);journal.record(journal.newID(),"assistant",response,true);
                    status=localMode?"Offline-only • private phone memory":"Basic offline • pair Mac for full AI";
                }
            }catch(Exception error){response="I couldn't save that message. Please try again.";status="Memory error";}
            reply=response;emotion=mood;subtitle=sub;busy=false;notifyChanged();
            final String spoken=response,language=lang;
            main.post(()->speak(spoken,language));
        });
    }
    private boolean screenRelated(String text){
        String s=text.toLowerCase(Locale.ROOT);
        return s.contains("screen")||s.contains("this reel")||s.contains("this page")||s.contains("what is this")||s.contains("what's this")||s.equals("explain this");
    }
    private String offline(String q){
        String t=q.toLowerCase(Locale.ROOT);
        if(t.startsWith("remember:")||t.startsWith("remember that "))return "I saved that locally. It can sync when the Mac is connected.";
        if(t.equals("memory")||t.contains("what do you remember"))return journal.recall();
        if(t.equals("time")||t.equals("what time is it"))return java.text.DateFormat.getTimeInstance(java.text.DateFormat.SHORT).format(new Date());
        if(t.equals("date")||t.equals("what is today's date"))return java.text.DateFormat.getDateInstance().format(new Date());
        if(t.equals("hi")||t.equals("hello")||t.equals("hey"))return "Hi. I'm here. Connect your Mac for advanced AI.";
        return "I've saved what you said. The Mac's full AI is not available right now. I can remember notes, tell the time, and continue our conversation when connected.";
    }
    void speak(String text,String language){
        if(!ttsReady||tts==null||text.isEmpty()){restartListening();return;}
        Locale locale=Locale.forLanguageTag(language);
        if(locale.getLanguage().isEmpty())locale=Locale.ENGLISH;
        // Use available non-network voices. If absent, leave the text visible.
        Voice best=null;
        Set<Voice> voices=tts.getVoices();
        if(voices!=null)for(Voice v:voices){
            if(v.isNetworkConnectionRequired()||!v.getLocale().getLanguage().equals(locale.getLanguage()))continue;
            if(best==null||v.getQuality()>best.getQuality())best=v;
        }
        if(best==null){status="Offline voice unavailable for "+locale.getLanguage();notifyChanged();restartListening();return;}
        final Voice preferred=best;
        ArrayList<Voice> peers=new ArrayList<>();
        if(voices!=null)for(Voice v:voices)if(!v.isNetworkConnectionRequired()&&v.getQuality()==preferred.getQuality()&&v.getLocale().equals(preferred.getLocale()))peers.add(v);
        peers.sort(Comparator.comparing(Voice::getName));
        int index=Arrays.asList("Aster","Nova","Mira","Lyra").indexOf(character);
        if(!peers.isEmpty())best=peers.get(Math.max(0,index)%peers.size());
        tts.setVoice(best);tts.setSpeechRate(.90f);tts.setPitch(character.equals("Mira")?1.025f:character.equals("Lyra")?.985f:1.0f);
        String clean=text.replaceAll("(?s)```.*?```"," Code is in the text. ").replace("**","").replace("`","").replaceAll("https?://\\S+"," link ");
        speaking=true;notifyChanged();
        int result=tts.speak(clean.substring(0,Math.min(clean.length(),3900)),TextToSpeech.QUEUE_FLUSH,null,UUID.randomUUID().toString());
        if(result==TextToSpeech.ERROR){speaking=false;notifyChanged();restartListening();}
    }
    void toggleHandsFree(){
        if(handsFree||listening){endHandsFree();return;}
        handsFree=true;handsFreeDeadline=SystemClock.elapsedRealtime()+600000;
        listen();
    }
    void listen(){
        if(busy||listening)return;
        if(app.checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED){status="Allow microphone in the AsterDesk app.";endHandsFree();notifyChanged();return;}
        if(!SpeechRecognizer.isRecognitionAvailable(app)){status="No device speech service. Type instead.";endHandsFree();notifyChanged();return;}
        if(tts!=null)tts.stop();speaking=false;
        stopRecognizer();
        try{
            if(Build.VERSION.SDK_INT>=31&&SpeechRecognizer.isOnDeviceRecognitionAvailable(app))recognizer=SpeechRecognizer.createOnDeviceSpeechRecognizer(app);
            else recognizer=SpeechRecognizer.createSpeechRecognizer(app);
            final SpeechRecognizer active=recognizer;
            recognizer.setRecognitionListener(new RecognitionListener(){
                public void onReadyForSpeech(Bundle b){if(recognizer!=active)return;listening=true;status="Listening…";notifyChanged();}
                public void onBeginningOfSpeech(){}
                public void onRmsChanged(float f){}
                public void onBufferReceived(byte[] b){}
                public void onEndOfSpeech(){if(recognizer!=active)return;listening=false;status="Recognizing…";notifyChanged();}
                public void onError(int error){if(recognizer!=active)return;stopRecognizer();handsFree=false;status="Speech unavailable ("+error+"). Try again or type.";notifyChanged();}
                public void onResults(Bundle b){
                    if(recognizer!=active)return;
                    ArrayList<String> r=b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);stopRecognizer();
                    if(r!=null&&!r.isEmpty())send(r.get(0));else endHandsFree();
                }
                public void onPartialResults(Bundle b){}
                public void onEvent(int event,Bundle b){}
            });
            Intent i=new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            i.putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE,true);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE,app.getSharedPreferences("aster_private",0).getString("listen_lang","en-IN"));
            i.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS,1);
            listening=true;recognizer.startListening(i);notifyChanged();
        }catch(Exception e){stopRecognizer();handsFree=false;status="Speech recognition unavailable";notifyChanged();}
    }
    void restartListening(){
        if(handsFree&&OverlayService.running&&SystemClock.elapsedRealtime()<handsFreeDeadline&&!busy)
            main.postDelayed(()->{if(handsFree&&OverlayService.running&&!busy&&!speaking)listen();},600);
        else handsFree=false;
    }
    void endHandsFree(){handsFree=false;stopRecognizer();if(tts!=null)tts.stop();speaking=false;notifyChanged();}
    void stopRecognizer(){
        if(recognizer!=null){SpeechRecognizer r=recognizer;recognizer=null;try{r.cancel();r.destroy();}catch(Exception ignored){}}
        listening=false;
    }
}
