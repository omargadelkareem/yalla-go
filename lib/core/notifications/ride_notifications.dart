import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get_storage/get_storage.dart';
import '../session/rider_session.dart';

class RideNotifications {
  static final plugin = FlutterLocalNotificationsPlugin();
  static final box = GetStorage();
  static StreamSubscription<DatabaseEvent>? sub;
  static String? watching;
  static String get key => 'rideNotifications_${RiderSession.phoneKey}';
  static List<Map<String,dynamic>> get items => (box.read<List>(key) ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  static Future<void> init() async {
    try {
    await plugin.initialize(const InitializationSettings(android:AndroidInitializationSettings('@mipmap/ic_launcher')));
    await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (e) { debugPrint('Ride notification init: $e'); }
    final id=box.read<String>('activeRide_${RiderSession.phoneKey}');
    if(id!=null && RiderSession.hasUser) watch(id);
  }
  static void watch(String id) {
    if(watching==id)return;
    sub?.cancel();
    watching=id;
    final owner=RiderSession.phoneKey;
    box.write('activeRide_$owner',id);
    final ids=(box.read<List>('rideIds_$owner')??[]).whereType<String>().toList();
    if(!ids.contains(id)){ids.insert(0,id);box.write('rideIds_$owner',ids);}
    sub=FirebaseDatabase.instance.ref('rideRequests/$id').onValue.listen((event) async {
      if(RiderSession.phoneKey!=owner || watching!=id)return;
      final d=event.snapshot.value;
      if(d is! Map)return;
      final status=d['status'];
      final titles={'accepted':'تم قبول رحلتك','arrived':'الكابتن وصل','in_progress':'بدأت رحلتك','completed':'وصلت بالسلامة','cancelled':'تم إلغاء الرحلة'};
      final title=titles[status];
      if(title==null)return;
      final list=items;
      final eventId='$id-$status';
      if(!list.any((e)=>e['id']==eventId)){
        final body=status=='accepted'?'الكابتن في الطريق إليك':status=='completed'?'شكراً لاستخدام Yalla Go':title;
        list.insert(0,{'id':eventId,'title':title,'body':body,'time':DateTime.now().millisecondsSinceEpoch,'read':false});
        await box.write(key,list.take(100).toList());
        try{await plugin.show(eventId.hashCode & 0x7fffffff,title,body,const NotificationDetails(android:AndroidNotificationDetails('ride_updates','تحديثات الرحلة',importance:Importance.high,priority:Priority.high,playSound:true)));}catch(e){debugPrint('Ride notification show: $e');}
      }
      if(status=='completed'||status=='cancelled'){await box.remove('activeRide_$owner');await sub?.cancel();watching=null;}
    },onError:(Object e){debugPrint('Ride notification listener: $e');});
  }
  static Future<void> markRead() => box.write(key,items.map((e)=>{...e,'read':true}).toList());
  static void stop(){sub?.cancel();sub=null;watching=null;}
}
