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
    private var firstSync = true
    private fun access():Boolean = Build.VERSION.SDK_INT>=28 &&
        getSystemService(AppOpsManager::class.java).checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,android.os.Process.myUid(),packageName)==AppOpsManager.MODE_ALLOWED

    // Read screen transitions only. No app names or usage history leave this method.
    private fun screen(plan:JSONArray): List<Int> {
        val now=System.currentTimeMillis()
        val clock=Calendar.getInstance().apply{
            set(Calendar.HOUR_OF_DAY,0); set(Calendar.MINUTE,0); set(Calendar.SECOND,0); set(Calendar.MILLISECOND,0)
        }
        // Attribute an overnight interval to its wake-up day, including the
        // part before midnight. An interval still running tonight takes over.
        val last=plan.getJSONArray(plan.length()-1)
        val firstStart=plan.getJSONArray(0).getInt(0)
        val wraps=firstStart>0 && last.getInt(2)==0 && plan.length()>1
        val current=Calendar.getInstance()
        val minute=current.get(Calendar.HOUR_OF_DAY)*60+current.get(Calendar.MINUTE)
        val tonight=wraps && minute>=last.getInt(0)
        if(wraps){
            if(!tonight)clock.add(Calendar.DATE,-1)
            clock.set(Calendar.HOUR_OF_DAY,last.getInt(0)/60)
            clock.set(Calendar.MINUTE,last.getInt(0)%60)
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
        if(transitions.isEmpty())return listOf(0,0)
        var off=transitions.first().second==false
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
        val active=(plan.length()-1 downTo 0).firstOrNull{plan.getJSONArray(it).getInt(0)<=minute}?:plan.length()-1
        return listOf(slept,elapsed,if(plan.getJSONArray(active).getInt(2)==0)1 else 0,if(tonight)1 else 0)
    }
    override fun configureFlutterEngine(engine:FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"lifepet/system").setMethodCallHandler { call,result ->
            val prefs=store()
            when(call.method){
                "installedAt" -> result.success(packageManager.getPackageInfo(packageName,0).firstInstallTime)
                "exact" -> {
                    if(Build.VERSION.SDK_INT>=31) startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,android.net.Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "usage" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(null)
                }
                "notify" -> {
                    val manager=getSystemService(NotificationManager::class.java)
                    when {
                        Build.VERSION.SDK_INT>=33 && !manager.areNotificationsEnabled() &&
                            !prefs.getBoolean("asked",false) -> {
                            prefs.edit().putBoolean("asked",true).apply()
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),12)
                        }
                        Build.VERSION.SDK_INT>=26 && manager.areNotificationsEnabled() && manager.getNotificationChannel("plan")!=null ->
                            startActivity(Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE,packageName)
                                .putExtra(Settings.EXTRA_CHANNEL_ID,"plan"))
                        else -> startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:$packageName")))
                    }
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
                    val exact=Build.VERSION.SDK_INT<31 || getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
                    val allowed=access()
                    val monitor=enabled && call.argument<Boolean>("screen")==true && allowed
                    val changed=monitor!=prefs.getBoolean("monitor",false) || !prefs.contains("exact") || prefs.getBoolean("exact",false)!=exact || previous!=plan || prefs.getString("daily",null)!=daily ||
                        prefs.getString("temporaryDay",null)!=temporaryDay || prefs.getBoolean("enabled",false)!=enabled
                    val lastSync=prefs.getLong("lastSync",0L)
                    if(changed) Reminder.cancel(this)
                    prefs.edit().putLong("lastSync",System.currentTimeMillis()).putBoolean("monitor",monitor).putBoolean("exact",exact).putString("daily",daily).putString("temporaryDay",temporaryDay)
                        .putString("petName",call.argument<String>("petName"))
                        .putString("plan",plan).putBoolean("enabled",enabled)
                        .putString("name",call.argument<String>("name")).putString("status",call.argument<String>("status"))
                        .putBoolean("pink",call.argument<Boolean>("pink")==true)
                        .putString("avatar",call.argument<String>("avatar"))
                        .putLong("updated",call.argument<Number>("stamp")?.toLong() ?: 0L).apply()
                    if(changed || firstSync) {
                        firstSync=false
                        Reminder.schedule(this)
                        if(Build.VERSION.SDK_INT>=33 && !getSystemService(NotificationManager::class.java).areNotificationsEnabled()){
                            val blocks=JSONArray(plan)
                            if((enabled || (0 until blocks.length()).any{blocks.getJSONArray(it).optInt(7)>0}) && !prefs.getBoolean("asked",false)){
                                prefs.edit().putBoolean("asked",true).apply()
                                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),12)
                        }
                        }
                        ClockWidget().refresh(this)
                    }
                    if(!changed && enabled && lastSync>0L) Reminder().recover(this,lastSync)
                    PetWidget().refresh(this)
                    val sleep=if(allowed && call.argument<Boolean>("screen")==true)screen(JSONArray(plan)) else listOf(0,0)
                    val manager=getSystemService(NotificationManager::class.java)
                    val questionChannel=Build.VERSION.SDK_INT<26 || manager.getNotificationChannel("plan")?.importance!=NotificationManager.IMPORTANCE_NONE
                    result.success(mapOf("interactive" to getSystemService(android.os.PowerManager::class.java).isInteractive,"exact" to exact,"access" to allowed,"allowed" to (manager.areNotificationsEnabled() && (!enabled || questionChannel)),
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
        val manager=AppWidgetManager.getInstance(c)
        val targets=manager.getAppWidgetIds(ComponentName(c,PetWidget::class.java))
        if(targets.isEmpty())return
        val views=RemoteViews(c.packageName,R.layout.pet_widget)
        p.getString("avatar",null)?.let { encoded ->
            val bytes=android.util.Base64.decode(encoded,android.util.Base64.DEFAULT)
            views.setImageViewBitmap(R.id.friend_avatar,android.graphics.BitmapFactory.decodeByteArray(bytes,0,bytes.size))
        }
        views.setTextViewText(R.id.pet,p.getString("name","LifePet"))
        val time=p.getLong("updated",0)
        val stamp=if(time==0L)"" else android.text.format.DateFormat.format("dd.MM · HH:mm",time)
        views.setTextViewText(R.id.mood,p.getString("status","Открыть LifePet"))
        views.setTextViewText(R.id.friend_stamp,stamp)
        views.setInt(R.id.card,"setBackgroundColor",android.graphics.Color.parseColor(if(p.getBoolean("pink",false))"#ffc4d8" else "#fff9ee"))
        views.setOnClickPendingIntent(R.id.card,c.launch())
        manager.updateAppWidget(targets,views)
    }
}

class Reminder:BroadcastReceiver(){
    companion object{
        private fun day(time:Long)=SimpleDateFormat("dd.MM.yyyy",Locale.US).format(java.util.Date(time))
        fun planAt(p:SharedPreferences,time:Long):JSONArray {
            val temporary=p.getString("temporaryDay",null)
            val key=if(temporary==null || temporary==day(time)) "plan" else "daily"
            return JSONArray(p.getString(key,"[]"))
        }
        private fun count(p:SharedPreferences)=maxOf(JSONArray(p.getString("plan","[]")).length(),
            JSONArray(p.getString("daily","[]")).length())
        private fun nightIntent(c:Context)=PendingIntent.getBroadcast(c,0,
            Intent(c,Reminder::class.java).setAction("night"),flags)

        // A non-wakeup alarm must never wake the phone just to check sleep.
        private fun checkLater(c:Context,minutes:Int){
            c.getSystemService(AlarmManager::class.java).set(
                AlarmManager.RTC,System.currentTimeMillis()+minutes*60000L,nightIntent(c))
        }
        fun cancel(c:Context){
            c.getSystemService(AlarmManager::class.java).cancel(nightIntent(c))
            for(i in 0 until count(c.store())){
                c.getSystemService(AlarmManager::class.java).cancel(pending(c,i,0))
            }
        }
        private fun pending(c:Context,i:Int,time:Long)=PendingIntent.getBroadcast(c,i,
            Intent(c,Reminder::class.java).setAction("block").putExtra("i",i).putExtra("time",time),flags)
        // One alarm per boundary handles both the closing question and the new block.
        fun schedule(c:Context,only:Int?=null){
            val p=c.store()
            val now=System.currentTimeMillis()
            val questions=p.getBoolean("enabled",false) || ClockWidget.ids(c).isNotEmpty()
            if(only==null && p.getBoolean("monitor",false)){
                val plan=planAt(p,now)
                val clock=Calendar.getInstance()
                val minute=clock.get(Calendar.HOUR_OF_DAY)*60+clock.get(Calendar.MINUTE)
                val active=(plan.length()-1 downTo 0).firstOrNull{plan.getJSONArray(it).getInt(0)<=minute}?:plan.length()-1
                if(active>=0 && plan.getJSONArray(active).getInt(2)==0)checkLater(c,15)
            }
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
                    val alarms=c.getSystemService(AlarmManager::class.java)
                    val alarm=pending(c,i,time)
                    if(Build.VERSION.SDK_INT<31 || alarms.canScheduleExactAlarms()){
                        try {
                            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,alarm)
                            continue
                        } catch (_:SecurityException) { /* permission revoked */ }
                    }
                    alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,alarm)
                }
            }
        }
    }

    private fun bedtime(c:Context){
        val p=c.store()
        if(!p.getBoolean("monitor",false))return
        val clock=Calendar.getInstance()
        val now=clock.timeInMillis
        val plan=planAt(p,now)
        val minute=clock.get(Calendar.HOUR_OF_DAY)*60+clock.get(Calendar.MINUTE)
        val index=(plan.length()-1 downTo 0).firstOrNull{plan.getJSONArray(it).getInt(0)<=minute}?:plan.length()-1
        val block=plan.optJSONArray(index)?:return
        if(block.getInt(2)!=0)return
        if(minute<block.getInt(0))clock.add(Calendar.DATE,-1)
        val key=day(clock.timeInMillis)+"|"+block.optLong(5,block.getLong(0))
        if(p.getString("lastNight",null)==key)return
        val manager=c.getSystemService(NotificationManager::class.java)
        if(!manager.areNotificationsEnabled())return
        if(!c.getSystemService(android.os.PowerManager::class.java).isInteractive ||
            c.getSystemService(KeyguardManager::class.java).isKeyguardLocked){
            checkLater(c,30)
            return
        }
        val builder=if(Build.VERSION.SDK_INT>=26){
            manager.createNotificationChannel(NotificationChannel("night","Пора спать",NotificationManager.IMPORTANCE_LOW))
            Notification.Builder(c,"night").setTimeoutAfter(15*60000L)
        } else Notification.Builder(c).setPriority(Notification.PRIORITY_LOW)
        manager.notify(20000,builder.setSmallIcon(R.drawable.ic_paw_notification)
            .setContentTitle(p.getString("petName","LifePet"))
            .setContentText("Уже время сна. Давай отложим телефон и отдохнём?")
            .setAutoCancel(true).setContentIntent(c.launch()).build())
        p.edit().putString("lastNight",key).apply()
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
        builder.setSmallIcon(R.drawable.ic_paw_notification).setAutoCancel(true)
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
    // If Android deferred a boundary, foreground sync can still deliver
    // the question for five minutes. A dismissed notice stays dismissed.
    fun recover(c:Context,lastSync:Long){
        val p=c.store()
        val now=System.currentTimeMillis()
        val clock=Calendar.getInstance()
        val plan=planAt(p,now)
        val minute=clock.get(Calendar.HOUR_OF_DAY)*60+clock.get(Calendar.MINUTE)
        val slot=(plan.length()-1 downTo 0).firstOrNull{plan.getJSONArray(it).getInt(0)<=minute}?:return
        val start=plan.getJSONArray(slot).getInt(0)
        if(minute-start>=5)return
        clock.set(Calendar.HOUR_OF_DAY,start/60)
        clock.set(Calendar.MINUTE,start%60)
        clock.set(Calendar.SECOND,0)
        clock.set(Calendar.MILLISECOND,0)
        val time=clock.timeInMillis
        if(time<=lastSync || time>now)return
        question(c,slot,time,start)
    }

    override fun onReceive(c:Context,intent:Intent){
        val p=c.store()
        val slot=intent.getIntExtra("i",-1)
        val manager=c.getSystemService(NotificationManager::class.java)
        if(intent.action=="night"){bedtime(c);return}
        if(intent.action=="decline"){manager.cancel(slot);return}
        if(intent.action=="answer"){
            val entry=intent.getStringExtra("value")!!+"|"+System.currentTimeMillis()
            val answers=p.getStringSet("answers",emptySet())!! + entry
            p.edit().putStringSet("answers",answers).commit()
            manager.cancel(slot)
            return
        }
        ClockWidget().refresh(c)
        if(intent.action!="block"){schedule(c);return}
        schedule(c,slot)
        val time=intent.getLongExtra("time",0)
        val active=planAt(p,time)
        val opening=active.optJSONArray(slot)?:return
        manager.cancel(20000)
        if(opening.getInt(2)==0 && p.getBoolean("monitor",false))checkLater(c,15)
        startNotice(c,active,slot)
        question(c,slot,time,opening.getInt(0))
    }

    private fun question(c:Context,slot:Int,time:Long,start:Int){
        val p=c.store()
        val manager=c.getSystemService(NotificationManager::class.java)
        if(!p.getBoolean("enabled",false))return
        val plan=planAt(p,time-1)
        if(plan.length()==0)return
        val i=if(slot==0)plan.length()-1 else slot-1
        val b=plan.getJSONArray(i)
        val day=day(time-1)
        val id=b.optLong(5,b.getLong(0))
        val key="$day|$id"
        if(p.getStringSet("done",emptySet())!!.contains(key))return
        val posted="question:$key"
        if(p.getBoolean(posted,false))return
        val end=start.let { if(it==0) 1440 else it }
        val builder=if(Build.VERSION.SDK_INT>=26){
            manager.createNotificationChannel(NotificationChannel("plan","План дня",NotificationManager.IMPORTANCE_HIGH))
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
        builder.setSmallIcon(R.drawable.ic_paw_notification).setContentTitle("LifePet · "+b.getString(1))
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
            val edit=p.edit().putBoolean(posted,true)
            val yesterday=Companion.day(time-86400000L)
            for(k in p.all.keys) {
                if(k.startsWith("question:") && !k.startsWith("question:$day|") &&
                    !k.startsWith("question:$yesterday|"))edit.remove(k)
            }
            edit.apply()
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

class ClockWidget:AppWidgetProvider(){
    companion object {
        fun ids(c:Context)=AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c,ClockWidget::class.java))
    }
    override fun onUpdate(c:Context,m:AppWidgetManager,ids:IntArray){ refresh(c); Reminder.schedule(c) }
    fun refresh(c:Context){
        val targets=ids(c)
        if(targets.isEmpty())return
        val now=Calendar.getInstance()
        val plan=Reminder.planAt(c.store(),now.timeInMillis)
        val v=RemoteViews(c.packageName,R.layout.day_widget)
        v.setOnClickPendingIntent(R.id.day_panel,c.launch())
        v.setTextViewText(R.id.current_block,"Открыть LifePet")
        if(plan.length()>0){
            val minute=now.get(Calendar.HOUR_OF_DAY)*60+now.get(Calendar.MINUTE)
            val colors=listOf("#BCA6F9","#FFDA70","#84C8FA","#FFAB88","#8EDBB2","#FFAAC6","#7ADAD5")
            val bitmap=android.graphics.Bitmap.createBitmap(360,360,android.graphics.Bitmap.Config.ARGB_8888)
            val canvas=android.graphics.Canvas(bitmap)
            val paint=android.graphics.Paint(1)
            val ink=android.graphics.Color.parseColor("#382B28")
            val active=(plan.length()-1 downTo 0).firstOrNull{plan.getJSONArray(it).getInt(0)<=minute}?:plan.length()-1
            for(i in 0 until plan.length()){
                val b=plan.getJSONArray(i)
                val start=b.getInt(0)
                val end=plan.getJSONArray((i+1)%plan.length()).getInt(0)
                val sweep=if(end>start) end-start else end+1440-start
                paint.style=android.graphics.Paint.Style.STROKE
                paint.strokeWidth=if(i==active) 66f else 48f
                paint.color=android.graphics.Color.parseColor(colors[b.optInt(4,b.getInt(2)).coerceIn(0,6)])
                canvas.drawArc(42f,42f,318f,318f,start/4f-90f,(sweep/4f-1).coerceAtLeast(.2f),false,paint)
            }
            paint.style=android.graphics.Paint.Style.FILL
            paint.textAlign=android.graphics.Paint.Align.CENTER
            paint.color=ink
            paint.textSize=29f
            paint.isFakeBoldText=true
            for(h in 0..18 step 6){
                val angle=h*Math.PI/12
                canvas.drawText(String.format(Locale.US,"%02d",h),180f+80f*Math.sin(angle).toFloat(),190f-80f*Math.cos(angle).toFloat(),paint)
            }
            val next=plan.getJSONArray((active+1)%plan.length())
            val end=next.getInt(0)
            v.setImageViewBitmap(R.id.dial,bitmap)
            v.setTextViewText(R.id.current_block,plan.getJSONArray(active).getString(1))
            v.setTextViewText(R.id.next_block,String.format(Locale.US,"%02d:%02d · %s",end/60,end%60,next.getString(1)))
        }
        AppWidgetManager.getInstance(c).updateAppWidget(targets,v)
    }
}
