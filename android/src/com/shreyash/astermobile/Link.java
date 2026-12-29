package com.shreyash.astermobile;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import org.json.*;
import java.io.*;
import java.net.*;
import java.security.*;
import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import javax.crypto.*;
import javax.crypto.spec.GCMParameterSpec;
import javax.net.ssl.*;
import java.nio.charset.StandardCharsets;
import java.util.Locale;

final class Link {
    final String host,token,pin;
    final int port;
    Link(String h,int p,String t,String f){host=h;port=p;token=t;pin=f.toLowerCase(Locale.ROOT);}
    static Link fromCode(String code)throws Exception{
        if(!code.trim().startsWith("ASTER1."))throw new IOException("Pairing code must start with ASTER1.");
        String body=code.trim().substring(7);
        JSONObject j=new JSONObject(new String(Base64.decode(body,Base64.URL_SAFE|Base64.NO_WRAP|Base64.NO_PADDING),StandardCharsets.UTF_8));
        String h=j.getString("host"), t=j.getString("token"), f=j.getString("pin");int p=j.getInt("port");
        if(!h.matches("[A-Za-z0-9.-]{1,120}") || p<1024 || p>65535 || !t.matches("[A-Za-z0-9_-]{35,100}") || !f.matches("[A-Fa-f0-9]{64}")) throw new IOException("Invalid pairing code.");
        return new Link(h,p,t,f);
    }
    static final String ALIAS="AsterDeskPairingKey";
    static SecretKey key()throws Exception{
        KeyStore ks=KeyStore.getInstance("AndroidKeyStore");ks.load(null);
        Key k=ks.getKey(ALIAS,null);
        if(k instanceof SecretKey)return (SecretKey)k;
        KeyGenerator kg=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
        kg.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return kg.generateKey();
    }
    static void save(Context c,String code)throws Exception{
        Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE,key());
        byte[] encrypted=cipher.doFinal(code.getBytes(StandardCharsets.UTF_8));
        c.getSharedPreferences("aster_private",0).edit().putString("pair_iv",Base64.encodeToString(cipher.getIV(),Base64.NO_WRAP)).putString("pair_data",Base64.encodeToString(encrypted,Base64.NO_WRAP)).apply();
    }
    static Link load(Context c){
        try{
            SharedPreferences p=c.getSharedPreferences("aster_private",0);
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE,key(),new GCMParameterSpec(128,Base64.decode(p.getString("pair_iv",""),Base64.NO_WRAP)));
            return fromCode(new String(cipher.doFinal(Base64.decode(p.getString("pair_data",""),Base64.NO_WRAP)),StandardCharsets.UTF_8));
        }catch(Exception e){return null;}
    }
    static void forget(Context c){c.getSharedPreferences("aster_private",0).edit().remove("pair_iv").remove("pair_data").apply();}
    static String fingerprint(X509Certificate cert)throws Exception{
        byte[] hash=MessageDigest.getInstance("SHA-256").digest(cert.getEncoded());
        StringBuilder b=new StringBuilder();
        for(byte v:hash)b.append(String.format(Locale.ROOT,"%02x",v & 255));
        return b.toString();
    }
    JSONObject post(String path,JSONObject data,int timeout)throws Exception{
        if(!path.matches("/v1/(sync|chat|clear)"))throw new IOException("Invalid endpoint.");
        SSLContext tls=SSLContext.getInstance("TLS");
        // Trust exactly the SHA-256 fingerprint from the user's private pairing code.
        // No system-wide TLS configuration, no trust-all manager.
        X509TrustManager tm=new X509TrustManager(){
            public X509Certificate[] getAcceptedIssuers(){return new X509Certificate[0];}
            public void checkClientTrusted(X509Certificate[] chain,String auth)throws CertificateException{throw new CertificateException("No client trust.");}
            public void checkServerTrusted(X509Certificate[] chain,String auth)throws CertificateException{
                try{if(chain==null||chain.length<1)throw new CertificateException("Missing certificate.");
                    chain[0].checkValidity();
                    if(!MessageDigest.isEqual(pin.getBytes(StandardCharsets.US_ASCII),fingerprint(chain[0]).getBytes(StandardCharsets.US_ASCII)))throw new CertificateException("Paired certificate mismatch.");
                }catch(Exception e){throw new CertificateException(e);}
            }
        };
        tls.init(null,new TrustManager[]{tm},new SecureRandom());
        URL u=new URL("https",host,port,path);
        HttpsURLConnection conn=(HttpsURLConnection)u.openConnection(Proxy.NO_PROXY);
        conn.setSSLSocketFactory(tls.getSocketFactory());
        conn.setHostnameVerifier((name,session)->{
            try{return host.equalsIgnoreCase(name)&&MessageDigest.isEqual(pin.getBytes(StandardCharsets.US_ASCII),fingerprint((X509Certificate)session.getPeerCertificates()[0]).getBytes(StandardCharsets.US_ASCII));}
            catch(Exception e){return false;}
        });
        conn.setInstanceFollowRedirects(false);
        conn.setConnectTimeout(3500);conn.setReadTimeout(timeout);
        conn.setRequestMethod("POST");conn.setDoOutput(true);
        conn.setRequestProperty("Authorization","Bearer "+token);
        conn.setRequestProperty("Content-Type","application/json");
        byte[] bytes=data.toString().getBytes(StandardCharsets.UTF_8);conn.setFixedLengthStreamingMode(bytes.length);
        try{
            try(OutputStream out=conn.getOutputStream()){out.write(bytes);}
            int status=conn.getResponseCode();
            InputStream in=status<400?conn.getInputStream():conn.getErrorStream();
            ByteArrayOutputStream buffer=new ByteArrayOutputStream();
            if(in!=null)try(InputStream input=in){byte[] b=new byte[8192];int n;while((n=input.read(b))!=-1){if(buffer.size()+n>2500000)throw new IOException("Response too large.");buffer.write(b,0,n);}}
            JSONObject result=new JSONObject(new String(buffer.toByteArray(),StandardCharsets.UTF_8));
            if(status<200||status>=300)throw new IOException(result.optString("error","HTTP "+status));
            return result;
        }finally{conn.disconnect();}
    }
}
