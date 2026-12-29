package com.shreyash.astermobile;
import android.content.Context;
import android.util.AtomicFile;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import org.json.*;

final class Journal {
    private final AtomicFile file;
    private final LinkedHashMap<String,JSONObject> rows=new LinkedHashMap<>();
    private final LinkedHashSet<String> pending=new LinkedHashSet<>();
    private String generation="";
    Journal(Context c){
        file=new AtomicFile(new File(c.getFilesDir(),"memory.json"));
        try{
            JSONObject j=new JSONObject(new String(file.readFully(),StandardCharsets.UTF_8));
            generation=j.optString("generation");
            JSONArray arr=j.optJSONArray("events"),p=j.optJSONArray("pending");
            if(arr!=null)for(int i=0;i<arr.length();i++){JSONObject x=arr.optJSONObject(i);if(x!=null)rows.put(x.optString("id"),x);}
            if(p!=null)for(int i=0;i<p.length();i++)pending.add(p.optString(i));
        }catch(Exception ignored){}
    }
    synchronized String generation(){return generation;}
    synchronized String newID(){return UUID.randomUUID().toString();}
    synchronized JSONObject record(String id,String role,String text,boolean queue)throws JSONException{
        JSONObject x=new JSONObject().put("id",id).put("role",role).put("text",text).put("device","phone").put("created",System.currentTimeMillis()).put("generation",generation);
        rows.put(id,x);if(queue)pending.add(id);save();return x;
    }
    synchronized void merge(JSONObject result)throws JSONException{
        String g=result.getString("generation");
        if(!g.equals(generation)){
            if(generation.isEmpty()){
                generation=g;
                // First pairing: attach queued phone conversations to the newly trusted journal.
                for(JSONObject row:rows.values()){row.put("generation",g);pending.add(row.optString("id"));}
            }else{
                // Remote clear or different Mac: never resurrect the previous shared history.
                rows.clear();pending.clear();generation=g;
            }
        }
        JSONArray list=result.optJSONArray("events");
        if(list!=null)for(int i=0;i<list.length();i++){JSONObject e=list.optJSONObject(i);if(e!=null&&generation.equals(e.optString("generation"))){rows.put(e.optString("id"),e);pending.remove(e.optString("id"));}}
        JSONArray accepted=result.optJSONArray("accepted");
        if(accepted!=null)for(int i=0;i<accepted.length();i++)pending.remove(accepted.optString(i));
        JSONObject event=result.optJSONObject("event");
        if(event!=null){rows.put(event.optString("id"),event);pending.remove(event.optString("id"));}
        save();
    }
    synchronized JSONObject syncRequest()throws JSONException{
        JSONArray list=new JSONArray();
        for(String id:pending){JSONObject j=rows.get(id);if(j!=null&&generation.equals(j.optString("generation"))){list.put(j);if(list.length()==80)break;}}
        return new JSONObject().put("generation",generation).put("events",list);
    }
    synchronized void acknowledged(String id){pending.remove(id);save();}
    synchronized void clearLocal(){rows.clear();pending.clear();save();}
    synchronized List<JSONObject> latest(){
        ArrayList<JSONObject> list=new ArrayList<>(rows.values());
        list.sort(Comparator.comparingLong(e->e.optLong("created")));
        return list;
    }
    synchronized String recall(){
        ArrayList<String> notes=new ArrayList<>();
        for(JSONObject e:latest())if("user".equals(e.optString("role"))&&e.optString("text").toLowerCase(Locale.ROOT).startsWith("remember:"))notes.add(e.optString("text").substring(9).trim());
        return notes.isEmpty()?"No explicit notes yet. Say remember: and a preference.":String.join("; ",notes.subList(Math.max(0,notes.size()-8),notes.size()));
    }
    private synchronized void save(){
        while(rows.size()>400){
            String remove=rows.keySet().iterator().next();rows.remove(remove);pending.remove(remove);
        }
        FileOutputStream out=null;
        try{
            JSONObject j=new JSONObject().put("generation",generation).put("events",new JSONArray(new ArrayList<>(rows.values()))).put("pending",new JSONArray(new ArrayList<>(pending)));
            out=file.startWrite();out.write(j.toString().getBytes(StandardCharsets.UTF_8));file.finishWrite(out);
        }catch(Exception e){if(out!=null)file.failWrite(out);}
    }
}
