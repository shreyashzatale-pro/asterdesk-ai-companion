package com.shreyash.astermobile;
import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
import org.json.JSONObject;
import java.util.*;

public class MainActivity extends Activity {
    static final int BG=0xff11131e,PANEL=0xff202334,TEXT=0xfff6f5ff,MUTED=0xffb3b5c7,PURPLE=0xff7961ee;
    private Session session;
    private TextView status,headline,empty;
    private ImageView character;
    private LinearLayout messages;
    private ScrollView scroll;
    private EditText input;
    private Button floating,screen,mic;
    private final Handler main=new Handler(Looper.getMainLooper());
    private Runnable observer, syncPulse;
    private boolean visible=true;
    int dp(float d){return (int)(getResources().getDisplayMetrics().density*d+.5f);}
    TextView text(String s,int sp,int color){TextView t=new TextView(this);t.setText(s);t.setTextSize(sp);t.setTextColor(color);return t;}
    GradientDrawable bg(int c,int radius){GradientDrawable b=new GradientDrawable();b.setColor(c);b.setCornerRadius(dp(radius));return b;}
    Button button(String label,View.OnClickListener click){Button b=new Button(this);b.setText(label);b.setAllCaps(false);b.setTextSize(14);b.setTextColor(TEXT);b.setBackground(bg(PANEL,12));b.setOnClickListener(click);return b;}
    void rowButton(LinearLayout row,Button b){LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(0,dp(44),1);p.setMargins(dp(3),dp(3),dp(3),dp(3));row.addView(b,p);}
    @Override public void onCreate(Bundle state){
        super.onCreate(state);session=Session.get(this);getWindow().setStatusBarColor(BG);getWindow().setNavigationBarColor(BG);
        LinearLayout root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);root.setPadding(dp(14),dp(10),dp(14),dp(10));root.setBackgroundColor(BG);
        LinearLayout header=new LinearLayout(this);header.setGravity(Gravity.CENTER_VERTICAL);
        character=new ImageView(this);character.setScaleType(ImageView.ScaleType.FIT_CENTER);header.addView(character,new LinearLayout.LayoutParams(dp(78),dp(112)));
        LinearLayout info=new LinearLayout(this);info.setOrientation(LinearLayout.VERTICAL);info.setPadding(dp(10),0,0,0);
        headline=text("Aster",25,TEXT);headline.setTypeface(null,Typeface.BOLD);info.addView(headline);
        status=text("Pair your Mac",13,MUTED);status.setPadding(0,dp(4),0,0);info.addView(status);
        info.addView(text("Private companion • shared memory",12,MUTED));
        header.addView(info,new LinearLayout.LayoutParams(0,-2,1));
        Button menu=button("⋯",v->options());header.addView(menu,new LinearLayout.LayoutParams(dp(46),dp(42)));
        root.addView(header);
        LinearLayout controls=new LinearLayout(this);rowButton(controls,button("Pair Mac",v->pairDialog()));
        floating=button("Show companion",v->toggleOverlay());rowButton(controls,floating);
        screen=button("Screen",v->toggleScreen());rowButton(controls,screen);root.addView(controls);
        LinearLayout separator=new LinearLayout(this);separator.setBackgroundColor(0xff2d3042);root.addView(separator,new LinearLayout.LayoutParams(-1,dp(1)));
        scroll=new ScrollView(this);scroll.setFillViewport(true);messages=new LinearLayout(this);messages.setOrientation(LinearLayout.VERTICAL);messages.setPadding(0,dp(12),0,dp(10));scroll.addView(messages);
        root.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
        LinearLayout compose=new LinearLayout(this);compose.setGravity(Gravity.CENTER_VERTICAL);
        input=new EditText(this);input.setSingleLine(false);input.setMaxLines(4);input.setTextColor(TEXT);input.setHintTextColor(MUTED);input.setTextSize(15);input.setHint("Talk to "+session.character+"…");input.setPadding(dp(12),dp(10),dp(12),dp(10));input.setBackground(bg(PANEL,14));
        compose.addView(input,new LinearLayout.LayoutParams(0,-2,1));
        mic=button("Mic",v->microphone());LinearLayout.LayoutParams mp=new LinearLayout.LayoutParams(dp(54),dp(48));mp.setMargins(dp(6),0,0,0);compose.addView(mic,mp);
        Button send=button("Send",v->send());send.setBackground(bg(PURPLE,14));LinearLayout.LayoutParams sp=new LinearLayout.LayoutParams(dp(63),dp(48));sp.setMargins(dp(6),0,0,0);compose.addView(send,sp);root.addView(compose);
        setContentView(root);
        observer=()->update();session.observers.add(observer);update();
        syncPulse=()->{if(visible){session.sync();main.postDelayed(syncPulse,12000);}};
    }
    private void send(){String q=input.getText().toString();if(q.trim().isEmpty()||session.busy)return;input.setText("");session.send(q);}
    private void microphone(){
        if(checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED){requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO},51);return;}
        if(session.listening||session.handsFree){session.endHandsFree();return;}
        session.listen();
    }
    @Override public void onRequestPermissionsResult(int code,String[] perms,int[] result){
        super.onRequestPermissionsResult(code,perms,result);
        if(code==51&&result.length>0&&result[0]==PackageManager.PERMISSION_GRANTED)session.listen();
        else if(code==51)Toast.makeText(this,"Microphone was not allowed.",Toast.LENGTH_LONG).show();
    }
    private void toggleOverlay(){
        if(OverlayService.running){stopService(new Intent(this,OverlayService.class));session.notifyChanged();return;}
        if(!Settings.canDrawOverlays(this)){
            startActivityForResult(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,Uri.parse("package:"+getPackageName())),52);return;
        }
        startForegroundService(new Intent(this,OverlayService.class).setAction(OverlayService.SHOW));
        if(checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED)requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO},53);
    }
    private void toggleScreen(){
        if(OverlayService.capturing){startService(new Intent(this,OverlayService.class).setAction(OverlayService.STOP_SCREEN));return;}
        new AlertDialog.Builder(this).setTitle("Screen awareness").setMessage("Allow AsterDesk to keep a recent screen image in memory while active. Images are sent only to your paired Mac for screen-related questions, over the encrypted link. They are not saved. Stop from the notification or this button.")
            .setNegativeButton("Cancel",null).setPositiveButton("Continue",(d,w)->{
                MediaProjectionManager m=(MediaProjectionManager)getSystemService(MEDIA_PROJECTION_SERVICE);startActivityForResult(m.createScreenCaptureIntent(),54);
            }).show();
    }
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(request==52&&Settings.canDrawOverlays(this))toggleOverlay();
        if(request==54&&result==RESULT_OK&&data!=null){
            Intent i=new Intent(this,OverlayService.class).setAction(OverlayService.SCREEN).putExtra("projection_data",data).putExtra("result_code",result);
            startForegroundService(i);
        }
    }
    private void pairDialog(){
        EditText code=new EditText(this);code.setHint("ASTER1.…");code.setSingleLine(false);code.setTextSize(13);
        new AlertDialog.Builder(this).setTitle("Pair your Mac").setMessage("On your Mac, start AsterDesk Continuity. Copy its private pairing code here. Both devices must be on the same trusted Wi-Fi.").setView(code).setPositiveButton("Connect",(d,w)->session.pair(code.getText().toString())).setNegativeButton("Cancel",null).show();
    }
    private void options(){
        String[] opts={"Choose character","Listening language","Sync memory now",session.localMode?"Use Mac AI":"Offline-only basic mode","Clear shared history","Forget Mac pairing","Stop voice"};
        new AlertDialog.Builder(this).setTitle("Companion").setItems(opts,(d,i)->{
            if(i==0)new AlertDialog.Builder(this).setTitle("Choose character").setItems(new String[]{"Aster","Nova","Mira","Lyra"},(x,k)->session.changeCharacter(new String[]{"Aster","Nova","Mira","Lyra"}[k])).show();
            if(i==1){String[] names={"English (India)","English (US)","Hindi","Marathi","Telugu","Japanese","French","Spanish"};String[] codes={"en-IN","en-US","hi-IN","mr-IN","te-IN","ja-JP","fr-FR","es-ES"};new AlertDialog.Builder(this).setTitle("Listening language").setItems(names,(x,k)->getSharedPreferences("aster_private",0).edit().putString("listen_lang",codes[k]).apply()).show();}
            if(i==2)session.sync();
            if(i==3){session.localMode=!session.localMode;session.status=session.localMode?"Offline-only basic mode":"Mac AI enabled";session.notifyChanged();}
            if(i==4)new AlertDialog.Builder(this).setTitle("Delete shared history?").setMessage("This clears the shared conversation journal on your Mac and this phone when connected. Existing personal notes outside the journal are not deleted.").setNegativeButton("Cancel",null).setPositiveButton("Delete",(x,w)->session.clearHistory()).show();
            if(i==5)new AlertDialog.Builder(this).setTitle("Forget Mac pairing?").setMessage("Phone conversations remain in private storage. Pair again to reconnect.").setNegativeButton("Cancel",null).setPositiveButton("Forget",(x,w)->session.unpair()).show();
            if(i==6)session.endHandsFree();
        }).show();
    }
    private void update(){
        if(isFinishing())return;headline.setText(session.character);status.setText(session.status+(OverlayService.capturing?" • SCREEN":"")+(session.listening?" • MIC":""));
        character.setImageBitmap(session.image(""));input.setHint("Talk to "+session.character+"…");
        floating.setText(OverlayService.running?"Hide companion":"Show companion");screen.setText(OverlayService.capturing?"Pause screen":"Screen");mic.setText(session.listening?"Stop":"Mic");
        List<JSONObject> list=session.journal.latest();messages.removeAllViews();
        if(list.isEmpty()){
            TextView title=text("Your conversation follows you",19,TEXT);title.setTypeface(null,Typeface.BOLD);title.setPadding(dp(8),dp(20),dp(8),dp(6));messages.addView(title);
            TextView tip=text("Pair your Mac to share remembered conversations. You can start with a message such as “remember: my exam is on Monday”.",14,MUTED);tip.setPadding(dp(8),0,dp(8),dp(16));messages.addView(tip);
        }
        for(JSONObject e:list.subList(Math.max(0,list.size()-60),list.size())){
            boolean mine="user".equals(e.optString("role"));LinearLayout row=new LinearLayout(this);row.setGravity(mine?Gravity.END:Gravity.START);
            LinearLayout card=new LinearLayout(this);card.setOrientation(LinearLayout.VERTICAL);card.setPadding(dp(12),dp(8),dp(12),dp(10));card.setBackground(bg(mine?0xff493c91:PANEL,15));
            TextView who=text((mine?"You":session.character)+" • "+("mac".equals(e.optString("device"))?"Mac":"Phone"),11,0xffd1c8ff);card.addView(who);
            TextView line=text(e.optString("text"),15,TEXT);line.setTextIsSelectable(true);line.setPadding(0,dp(3),0,0);card.addView(line);
            LinearLayout.LayoutParams cp=new LinearLayout.LayoutParams(Math.min(dp(285),(int)(getResources().getDisplayMetrics().widthPixels*.79)), -2);cp.setMargins(dp(5),dp(5),dp(5),dp(5));row.addView(card,cp);messages.addView(row);
        }
        if(!session.subtitle.isEmpty()){TextView t=text("English: "+session.subtitle,12,MUTED);t.setPadding(dp(8),dp(3),dp(8),dp(6));messages.addView(t);}
        scroll.post(()->scroll.fullScroll(View.FOCUS_DOWN));
    }
    @Override protected void onResume(){super.onResume();visible=true;if(syncPulse!=null){main.removeCallbacks(syncPulse);main.post(syncPulse);}update();}
    @Override protected void onPause(){visible=false;if(syncPulse!=null)main.removeCallbacks(syncPulse);if(!OverlayService.running)session.endHandsFree();super.onPause();}
    @Override protected void onDestroy(){session.observers.remove(observer);if(syncPulse!=null)main.removeCallbacks(syncPulse);super.onDestroy();}
}
