package com.shreyash.astermobile;

import android.app.*;
import android.content.*;
import android.content.pm.ServiceInfo;
import android.graphics.*;
import android.hardware.display.*;
import android.media.*;
import android.media.projection.*;
import android.os.*;
import android.provider.Settings;
import android.view.*;
import android.widget.*;
import java.io.ByteArrayOutputStream;

public class OverlayService extends Service {
    public static final String SHOW="show",STOP="stop",SCREEN="screen",STOP_SCREEN="stop_screen";
    static volatile boolean running=false,capturing=false;
    static volatile byte[] frame;
    static volatile long frameAt;
    static byte[] recentFrame(){byte[] f=frame;return capturing&&f!=null&&SystemClock.elapsedRealtime()-frameAt<18000?f:null;}
    private Session session;
    private WindowManager wm;
    private LinearLayout holder;
    private ImageView avatar;
    private TextView bubble;
    private final Handler main=new Handler(Looper.getMainLooper());
    private WindowManager.LayoutParams lp;
    private int tick=0;
    private MediaProjection projection;
    private VirtualDisplay display;
    private ImageReader reader;
    private HandlerThread captureThread;
    private long lastCapture;
    private Runnable listener;
    private final BroadcastReceiver offReceiver=new BroadcastReceiver(){@Override public void onReceive(Context c,Intent i){session.endHandsFree();stopProjection();}};
    private int dp(float d){return (int)(d*getResources().getDisplayMetrics().density+.5f);}
    @Override public void onCreate(){
        super.onCreate();running=true;session=Session.get(this);wm=(WindowManager)getSystemService(WINDOW_SERVICE);
        NotificationManager nm=getSystemService(NotificationManager.class);
        NotificationChannel channel=new NotificationChannel("companion","AsterDesk Mobile",NotificationManager.IMPORTANCE_LOW);
        nm.createNotificationChannel(channel);
        listener=()->updateOverlay();session.observers.add(listener);
        registerReceiver(offReceiver,new IntentFilter(Intent.ACTION_SCREEN_OFF));
    }
    @Override public int onStartCommand(Intent intent,int flags,int startId){
        String action=intent==null?SHOW:intent.getAction();
        if(STOP.equals(action)){stopSelf();return START_NOT_STICKY;}
        if(STOP_SCREEN.equals(action)){stopProjection();updateNotification();return START_NOT_STICKY;}
        boolean capture=SCREEN.equals(action);
        startForegroundWithType(capture);
        if(Settings.canDrawOverlays(this))showOverlay();
        if(capture&&intent!=null){
            Intent data=intent.getParcelableExtra("projection_data");
            int code=intent.getIntExtra("result_code",Activity.RESULT_CANCELED);
            if(data!=null&&code==Activity.RESULT_OK)startProjection(code,data);
        }
        updateNotification();session.sync();
        main.removeCallbacks(pulse);main.post(pulse);
        return START_NOT_STICKY;
    }
    private void startForegroundWithType(boolean screen){
        Notification n=notification();
        if(Build.VERSION.SDK_INT>=29){
            int type=ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC;
            if(screen||capturing)type|=ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION;
            if(Build.VERSION.SDK_INT>=30 && checkSelfPermission(android.Manifest.permission.RECORD_AUDIO)==android.content.pm.PackageManager.PERMISSION_GRANTED)type|=ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE;
            startForeground(19,n,type);
        }else startForeground(19,n);
    }
    private Notification notification(){
        Intent open=new Intent(this,MainActivity.class);
        PendingIntent pi=PendingIntent.getActivity(this,1,open,PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        PendingIntent stop=PendingIntent.getService(this,2,new Intent(this,OverlayService.class).setAction(STOP),PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        PendingIntent pause=PendingIntent.getService(this,3,new Intent(this,OverlayService.class).setAction(STOP_SCREEN),PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder b=new Notification.Builder(this,"companion").setSmallIcon(android.R.drawable.ic_dialog_info).setContentTitle("AsterDesk • "+session.character).setContentText(capturing?"Screen awareness active • local Mac only":"Floating companion active").setOngoing(true).setContentIntent(pi).addAction(new Notification.Action.Builder(null,"Stop",stop).build());
        if(capturing)b.addAction(new Notification.Action.Builder(null,"Pause screen",pause).build());
        return b.build();
    }
    private void updateNotification(){try{getSystemService(NotificationManager.class).notify(19,notification());}catch(Exception ignored){}}
    private void showOverlay(){
        if(holder!=null)return;
        holder=new LinearLayout(this);holder.setOrientation(LinearLayout.VERTICAL);holder.setGravity(Gravity.CENTER);
        bubble=new TextView(this);bubble.setTextColor(Color.WHITE);bubble.setTextSize(12);bubble.setMaxLines(3);bubble.setGravity(Gravity.CENTER);
        bubble.setPadding(dp(8),dp(5),dp(8),dp(5));
        android.graphics.drawable.GradientDrawable bg=new android.graphics.drawable.GradientDrawable();bg.setColor(0xe81e2036);bg.setCornerRadius(dp(12));bubble.setBackground(bg);
        holder.addView(bubble,new LinearLayout.LayoutParams(dp(156),-2));
        avatar=new ImageView(this);avatar.setScaleType(ImageView.ScaleType.FIT_CENTER);
        holder.addView(avatar,new LinearLayout.LayoutParams(dp(145),dp(218)));
        LinearLayout actions=new LinearLayout(this);actions.setGravity(Gravity.CENTER);
        TextView talk=small("Talk");talk.setOnClickListener(v->{startForegroundWithType(false);session.toggleHandsFree();});
        TextView close=small("×");close.setOnClickListener(v->stopSelf());
        actions.addView(talk);actions.addView(close);holder.addView(actions);
        lp=new WindowManager.LayoutParams(dp(160),-2,WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE|WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,PixelFormat.TRANSLUCENT);
        lp.gravity=Gravity.TOP|Gravity.START;
        lp.x=getResources().getDisplayMetrics().widthPixels-dp(170);lp.y=dp(100);
        GestureDetector detector=new GestureDetector(this,new GestureDetector.SimpleOnGestureListener(){
            public boolean onDown(MotionEvent e){return true;}
            public boolean onSingleTapConfirmed(MotionEvent e){session.reply="I'm here.";session.emotion="happy";session.notifyChanged();return true;}
            public boolean onDoubleTap(MotionEvent e){startForegroundWithType(false);session.toggleHandsFree();return true;}
            public void onLongPress(MotionEvent e){Intent i=new Intent(OverlayService.this,MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);startActivity(i);}
        });
        avatar.setOnTouchListener(new View.OnTouchListener(){
            float x,y;int left,top;boolean drag;
            public boolean onTouch(View v,MotionEvent e){
                detector.onTouchEvent(e);
                switch(e.getActionMasked()){
                    case MotionEvent.ACTION_DOWN:x=e.getRawX();y=e.getRawY();left=lp.x;top=lp.y;drag=false;break;
                    case MotionEvent.ACTION_MOVE:
                        if(Math.abs(e.getRawX()-x)+Math.abs(e.getRawY()-y)>dp(7))drag=true;
                        if(drag){lp.x=Math.max(0,Math.min(getResources().getDisplayMetrics().widthPixels-dp(125),left+(int)(e.getRawX()-x)));
                            lp.y=Math.max(0,Math.min(getResources().getDisplayMetrics().heightPixels-dp(120),top+(int)(e.getRawY()-y)));
                            try{wm.updateViewLayout(holder,lp);}catch(Exception ignored){}
                        }break;
                }
                return true;
            }
        });
        try{wm.addView(holder,lp);}catch(Exception e){holder=null;avatar=null;bubble=null;}
        updateOverlay();
    }
    private TextView small(String s){TextView v=new TextView(this);v.setText(s);v.setTextColor(Color.WHITE);v.setTextSize(12);v.setPadding(dp(14),dp(6),dp(14),dp(6));v.setBackgroundColor(0xd3262744);return v;}
    private final Runnable pulse=new Runnable(){
        public void run(){
            if(!running)return;
            tick++;updateOverlay();
            android.os.PowerManager power=(android.os.PowerManager)getSystemService(POWER_SERVICE);
            if(tick%40==0 && power.isInteractive())session.sync();
            main.postDelayed(this,500);
        }
    };
    private void updateOverlay(){
        if(avatar==null)return;
        String pose="-stand";
        if(session.speaking&&tick%2==0)pose="-talk";
        else if(tick%17==0)pose="-blink";
        else if(session.character.equals("Aster")){
            if(session.emotion.equals("sad")||session.emotion.equals("crying"))pose="-crying";
            else if(session.emotion.equals("shy"))pose="-shy";
            else if(session.emotion.equals("angry"))pose="-angry";
            else if(session.emotion.equals("surprised"))pose="-surprised";
        }
        Bitmap b=session.image(pose);if(b!=null&&avatar.getTag()!=b){avatar.setImageBitmap(b);avatar.setTag(b);}
        avatar.setTranslationY(session.speaking?(float)Math.sin(tick)*dp(1.5f):0);
        String text=session.listening?"Listening…":session.busy?"Thinking…":session.reply.isEmpty()?session.character:session.reply;
        bubble.setText(text.length()>120?text.substring(0,117)+"…":text);
    }
    private void startProjection(int code,Intent data){
        stopProjection();
        try{
            MediaProjectionManager mgr=(MediaProjectionManager)getSystemService(MEDIA_PROJECTION_SERVICE);
            projection=mgr.getMediaProjection(code,data);
            if(projection==null)return;
            final MediaProjection active=projection;
            projection.registerCallback(new MediaProjection.Callback(){@Override public void onStop(){main.post(()->{if(projection==active)stopProjection();});}},main);
            int realW=getResources().getDisplayMetrics().widthPixels,realH=getResources().getDisplayMetrics().heightPixels;
            float scale=Math.min(1f,850f/Math.max(realW,realH));
            int w=Math.max(1,(int)(realW*scale)),h=Math.max(1,(int)(realH*scale));
            captureThread=new HandlerThread("aster-screen");captureThread.start();
            Handler worker=new Handler(captureThread.getLooper());
            reader=ImageReader.newInstance(w,h,PixelFormat.RGBA_8888,2);
            lastCapture=0;
            reader.setOnImageAvailableListener(r->{
                try(Image im=r.acquireLatestImage()){
                    if(im==null||!capturing||SystemClock.elapsedRealtime()-lastCapture<8000)return;
                    lastCapture=SystemClock.elapsedRealtime();
                    Image.Plane plane=im.getPlanes()[0];
                    int row=plane.getRowStride(),pix=plane.getPixelStride();
                    Bitmap wide=Bitmap.createBitmap(row/pix,h,Bitmap.Config.ARGB_8888);
                    wide.copyPixelsFromBuffer(plane.getBuffer());
                    Bitmap crop=Bitmap.createBitmap(wide,0,0,w,h);
                    ByteArrayOutputStream bytes=new ByteArrayOutputStream();
                    crop.compress(Bitmap.CompressFormat.JPEG,65,bytes);
                    if(crop!=wide)crop.recycle();wide.recycle();
                    byte[] result=bytes.toByteArray();
                    if(result.length<800000&&capturing){frame=result;frameAt=SystemClock.elapsedRealtime();}
                }catch(Exception ignored){}
            },worker);
            display=projection.createVirtualDisplay("AsterDesk private screen",w,h,getResources().getDisplayMetrics().densityDpi,DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,reader.getSurface(),null,worker);
            capturing=true;session.status="Screen awareness enabled";session.notifyChanged();updateNotification();
        }catch(Exception e){stopProjection();session.status="Screen capture unavailable; approve it again.";session.notifyChanged();}
    }
    private synchronized void stopProjection(){
        capturing=false;frame=null;frameAt=0;
        VirtualDisplay d=display;display=null;if(d!=null)d.release();
        ImageReader r=reader;reader=null;if(r!=null)r.close();
        MediaProjection p=projection;projection=null;if(p!=null)try{p.stop();}catch(Exception ignored){}
        HandlerThread h=captureThread;captureThread=null;if(h!=null)h.quitSafely();
        if(running){session.notifyChanged();updateNotification();}
    }
    @Override public void onDestroy(){
        running=false;main.removeCallbacks(pulse);session.endHandsFree();stopProjection();session.observers.remove(listener);
        try{unregisterReceiver(offReceiver);}catch(Exception ignored){}
        if(holder!=null)try{wm.removeView(holder);}catch(Exception ignored){}
        stopForeground(true);super.onDestroy();
    }
    @Override public IBinder onBind(Intent i){return null;}
}
