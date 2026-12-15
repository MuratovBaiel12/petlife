package com.example.petlife

import android.app.*
import android.app.usage.*
import android.appwidget.*
import android.content.*
import android.os.Build
import android.provider.Settings
import android.widget.RemoteViews
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Calendar
import java.text.SimpleDateFormat
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

private fun Context.store() = getSharedPreferences("life_bridge", Context.MODE_PRIVATE)
private const val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
private fun Context.launch() = PendingIntent.getActivity(this,0,Intent(this,MainActivity::class.java),flags)

class MainActivity : FlutterActivity() {
    private fun access():Boolean = Build.VERSION.SDK_INT>=28 &&
        getSystemService(AppOpsManager::class.java).checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,android.os.Process.myUid(),packageName)==AppOpsManager.MODE_ALLOWED

    // Read screen transitions only. No app names or usage history leave this method.
    private fun screen(plan:JSONArray): List<Int> {
        val now=System.currentTimeMillis()
        val clock=Calendar.getInstance().apply{
            set(Calendar.HOUR_OF_DAY,0); set(Calendar.MINUTE,0); set(Calendar.SECOND,0); set(Calendar.MILLISECOND,0)
        }
        val events=getSystemService(UsageStatsManager::class.java).queryEvents(clock.timeInMillis-86400000,now)
            ?: return listOf(0,0)
        val transitions=mutableListOf<Pair<Long,Boolean>>()
        val e=UsageEvents.Event()
        while(events.hasNextEvent()){
            events.getNextEvent(e)
            if(e.eventType==UsageEvents.Event.SCREEN_INTERACTIVE || e.eventType==UsageEvents.Event.SCREEN_NON_INTERACTIVE)
                transitions.add(e.timeStamp to (e.eventType==UsageEvents.Event.SCREEN_NON_INTERACTIVE))
        }
        var off=transitions.firstOrNull()?.second==false
        var n=0; var slept=0; var elapsed=0
        while(clock.timeInMillis+60000<=now){
            while(n<transitions.size && transitions[n].first<=clock.timeInMillis) off=transitions[n++].second
            val m=clock.get(Calendar.HOUR_OF_DAY)*60+clock.get(Calendar.MINUTE)
            val index=(plan.length()-1 downTo 0).firstOrNull{plan.getJSONArray(it).getInt(0)<=m} ?: (plan.length()-1)
            if(plan.getJSONArray(index).getInt(2)==0){
                elapsed++
                if(off)slept++
            }
            clock.add(Calendar.MINUTE,1)
        }
        return listOf(slept,elapsed)
    }
    override fun configureFlutterEngine(engine:FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"lifepet/system").setMethodCallHandler { call,result ->
            val prefs=store()
            when(call.method){
                "installedAt" -> result.success(packageManager.getPackageInfo(packageName,0).firstInstallTime)
                "usage" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }
                "notify" -> {
                    if(Build.VERSION.SDK_INT>=33 && !getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),12)
                    else startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "sync" -> {
                    val plan=call.argument<String>("plan")!!
                    val daily=call.argument<String>("daily")!!
                    val temporaryDay=call.argument<String>("temporaryDay")
                    val enabled=call.argument<Boolean>("alerts")==true
                    val done=call.argument<List<String>>("done")!!.toSet()
                    prefs.edit().putStringSet("done",done).apply()
                    for(n in getSystemService(NotificationManager::class.java).activeNotifications){
                        if(n.notification.extras.getString("question") in done)
                            getSystemService(NotificationManager::class.java).cancel(n.id)
                    }
                    val previous=prefs.getString("plan","")
                    val changed=previous!=plan || prefs.getString("daily",null)!=daily ||
                        prefs.getString("temporaryDay",null)!=temporaryDay || prefs.getBoolean("enabled",false)!=enabled
                    if(changed) Reminder.cancel(this)
                    prefs.edit().putString("daily",daily).putString("temporaryDay",temporaryDay)
                        .putString("petName",call.argument<String>("petName"))
                        .putString("plan",plan).putBoolean("enabled",enabled)
                        .putString("name",call.argument<String>("name")).putString("status",call.argument<String>("status"))
                        .putBoolean("pink",call.argument<Boolean>("pink")==true)
                        .putLong("updated",System.currentTimeMillis()).apply()
                    if(changed) {
                        Reminder.schedule(this)
                        if(Build.VERSION.SDK_INT>=33 && !getSystemService(NotificationManager::class.java).areNotificationsEnabled()){
                            val blocks=JSONArray(plan)
                            if((0 until blocks.length()).any{blocks.getJSONArray(it).optInt(7)>0})
                                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),12)
                        }
                    }
                    PetWidget().refresh(this)
                    val allowed=access()
                    val sleep=if(allowed && call.argument<Boolean>("screen")==true)screen(JSONArray(plan)) else listOf(0,0)
                    result.success(mapOf("access" to allowed,"allowed" to getSystemService(NotificationManager::class.java).areNotificationsEnabled(),
                        "sleep" to sleep,"answers" to prefs.getStringSet("answers",emptySet())!!.toList()))
                }
                "ack" -> {
                    val left=prefs.getStringSet("answers",emptySet())!! - call.arguments as List<String>
                    prefs.edit().putStringSet("answers",left).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}

class PetWidget:AppWidgetProvider(){
    override fun onUpdate(c:Context,m:AppWidgetManager,ids:IntArray)=refresh(c)
    fun refresh(c:Context){
        val p=c.store()
        val views=RemoteViews(c.packageName,R.layout.pet_widget)
        views.setTextViewText(R.id.pet,"🐱 "+p.getString("name","LifePet"))
        val stamp=android.text.format.DateFormat.format("HH:mm",p.getLong("updated",0))
        views.setTextViewText(R.id.mood,p.getString("status","Открыть")+" · "+stamp)
        views.setInt(R.id.card,"setBackgroundColor",android.graphics.Color.parseColor(if(p.getBoolean("pink",false))"#ffc4d8" else "#fff9ee"))
        views.setOnClickPendingIntent(R.id.card,c.launch())
        AppWidgetManager.getInstance(c).updateAppWidget(ComponentName(c,PetWidget::class.java),views)
    }
}

class Reminder:BroadcastReceiver(){
    companion object{
        private fun day(time:Long)=SimpleDateFormat("dd.MM.yyyy",Locale.US).format(java.util.Date(time))
        private fun planAt(p:SharedPreferences,time:Long):JSONArray {
            val temporary=p.getString("temporaryDay",null)
            val key=if(temporary==null || temporary==day(time)) "plan" else "daily"
            return JSONArray(p.getString(key,"[]"))
        }
        private fun count(p:SharedPreferences)=maxOf(JSONArray(p.getString("plan","[]")).length(),
            JSONArray(p.getString("daily","[]")).length())
        fun cancel(c:Context){
            for(i in 0 until count(c.store())){
                c.getSystemService(AlarmManager::class.java).cancel(pending(c,i,0))
                c.getSystemService(NotificationManager::class.java).cancel(i)
            }
        }
        private fun pending(c:Context,i:Int,time:Long)=PendingIntent.getBroadcast(c,i,
            Intent(c,Reminder::class.java).setAction("block").putExtra("i",i).putExtra("time",time),flags)
        // One alarm per boundary handles both the closing question and the new block.
        fun schedule(c:Context,only:Int?=null){
            val p=c.store()
            val now=System.currentTimeMillis()
            val questions=p.getBoolean("enabled",false)
            val scheduled=mutableSetOf<Int>()
            for(offset in 0..1){
                val date=Calendar.getInstance().apply {
                    add(Calendar.DATE,offset)
                    set(Calendar.HOUR_OF_DAY,0);set(Calendar.MINUTE,0)
                    set(Calendar.SECOND,0);set(Calendar.MILLISECOND,0)
                }
                val plan=planAt(p,date.timeInMillis)
                for(i in 0 until plan.length()){
                    if((only!=null && i!=only) || i in scheduled)continue
                    val block=plan.getJSONArray(i)
                    if(!questions && block.optInt(7)==0)continue
                    val minute=block.getInt(0)
                    date.set(Calendar.HOUR_OF_DAY,minute/60)
                    date.set(Calendar.MINUTE,minute%60)
                    val time=date.timeInMillis
                    if(time<=now)continue
                    scheduled.add(i)
                    c.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,time,pending(c,i,time))
                }
            }
        }
    }

    private fun startNotice(c:Context,plan:JSONArray,index:Int){
        val block=plan.getJSONArray(index)
        val level=block.optInt(7)
        if(level==0)return
        val call=level==2
        val manager=c.getSystemService(NotificationManager::class.java)
        if(!manager.areNotificationsEnabled())return
        val channel=if(call)"pet_calls" else "block_start"
        val ringtone=Settings.System.DEFAULT_RINGTONE_URI
        val builder=if(Build.VERSION.SDK_INT>=26){
            val config=NotificationChannel(channel,if(call)"Звонки питомца" else "Начало блока",NotificationManager.IMPORTANCE_HIGH)
            if(call)config.setSound(ringtone,android.media.AudioAttributes.Builder()
                .setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION_RINGTONE).build())
            manager.createNotificationChannel(config)
            Notification.Builder(c,channel)
        }else Notification.Builder(c).setPriority(Notification.PRIORITY_HIGH)
            .setSound(if(call) ringtone else Settings.System.DEFAULT_NOTIFICATION_URI)
        fun label(m:Int)=String.format(Locale.US,"%02d:%02d",m/60,m%60)
        val end=plan.getJSONArray((index+1)%plan.length()).getInt(0)
        val text=block.getString(1)+" · "+label(block.getInt(0))+" – "+label(end)
        val pet=c.store().getString("petName","Моти")
        val id=10000+index
        builder.setSmallIcon(R.mipmap.ic_launcher).setAutoCancel(true)
            .setContentTitle(if(call)"$pet звонит · тестовый вызов" else "LifePet · Начало блока")
            .setContentText(text).setContentIntent(c.launch())
        if(call){
            val accept=PendingIntent.getActivity(c,id,Intent(c,PetCall::class.java)
                .putExtra("text",text).putExtra("id",id),flags)
            val decline=PendingIntent.getBroadcast(c,id,Intent(c,Reminder::class.java)
                .setAction("decline").putExtra("i",id),flags)
            builder.setCategory(Notification.CATEGORY_CALL).setContentIntent(accept)
                .addAction(0,"Отклонить",decline).addAction(0,"Ответить",accept)
            if(Build.VERSION.SDK_INT>=26)builder.setTimeoutAfter(30000L)
        }
        manager.notify(id,builder.build())
    }
    override fun onReceive(c:Context,intent:Intent){
        val p=c.store()
        val slot=intent.getIntExtra("i",-1)
        val manager=c.getSystemService(NotificationManager::class.java)
        if(intent.action=="decline"){manager.cancel(slot);return}
        if(intent.action=="answer"){
            val entry=intent.getStringExtra("value")!!+"|"+System.currentTimeMillis()
            val answers=p.getStringSet("answers",emptySet())!! + entry
            p.edit().putStringSet("answers",answers).commit()
            manager.cancel(slot)
            return
        }
        if(intent.action!="block"){schedule(c);return}
        schedule(c,slot)
        val time=intent.getLongExtra("time",0)
        val active=planAt(p,time)
        val opening=active.optJSONArray(slot)?:return
        startNotice(c,active,slot)
        if(!p.getBoolean("enabled",false))return
        val plan=planAt(p,time-1)
        if(plan.length()==0)return
        val i=if(slot==0)plan.length()-1 else slot-1
        val b=plan.getJSONArray(i)
        val day=day(time-1)
        val id=b.optLong(5,b.getLong(0))
        val key="$day|$id"
        if(p.getStringSet("done",emptySet())!!.contains(key))return
        val end=opening.getInt(0).let { if(it==0) 1440 else it }
        val builder=if(Build.VERSION.SDK_INT>=26){
            manager.createNotificationChannel(NotificationChannel("plan","План дня",NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(c,"plan")
        }else Notification.Builder(c)
        builder.addExtras(android.os.Bundle().apply{putString("question",key)})
        val questionText=when(b.getInt(2)){
            0 -> "Удалось выспаться?"
            2 -> "Ты был на занятии «"+b.getString(1)+"»?"
            3 -> "Добрался до места?"
            5 -> "Удалось отдохнуть?"
            else -> "Удалось выполнить «"+b.getString(1)+"»?"
        }
        builder.setSmallIcon(R.mipmap.ic_launcher).setContentTitle("LifePet · "+b.getString(1))
            .setContentText(questionText).setContentIntent(c.launch()).setAutoCancel(true)
        for(answer in 0..1){
            val action=Intent(c,Reminder::class.java).setAction("answer").putExtra("i",i)
                .putExtra("value",key+"|"+answer)
            builder.addAction(0,if(answer==1)"Да" else "Нет",PendingIntent.getBroadcast(c,i*2+answer,action,flags))
        }
        if(manager.areNotificationsEnabled()){
            val question=JSONArray().put(day).put(b).put(end).toString()
            p.edit().putStringSet("answers",p.getStringSet("answers",emptySet())!! + question).commit()
            manager.notify(i,builder.build())
        }
    }
}

class PetCall:Activity(){
    override fun onCreate(state:android.os.Bundle?){
        super.onCreate(state)
        getSystemService(NotificationManager::class.java).cancel(intent.getIntExtra("id",-1))
        val pet=store().getString("petName","Моти")
        AlertDialog.Builder(this).setTitle("$pet · Тестовый звонок")
            .setMessage("Пора начинать!\n"+intent.getStringExtra("text"))
            .setPositiveButton("Открыть план"){_,_->launch().send()}
            .setNegativeButton("Завершить",null)
            .setOnDismissListener{finish()}.show()
    }
}
