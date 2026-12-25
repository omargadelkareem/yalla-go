import 'package:flutter/material.dart';
import '../../../../core/notifications/ride_notifications.dart';
import '../../../../core/theme/app_colors.dart';
class NotificationsPage extends StatefulWidget {
 const NotificationsPage({super.key});
 @override State<NotificationsPage> createState()=>_NotificationsPageState();
}
class _NotificationsPageState extends State<NotificationsPage>{
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:AppColors.background,appBar:AppBar(title:const Text('الإشعارات'),actions:[TextButton(onPressed:()async{await RideNotifications.markRead();if(mounted)setState((){});},child:const Text('قراءة الكل'))]),body:Directionality(textDirection:TextDirection.rtl,child:StreamBuilder<dynamic>(stream:Stream.periodic(const Duration(seconds:1)),builder:(context,s){
 final items=RideNotifications.items;
 if(items.isEmpty)return const Center(child:Text('لا توجد إشعارات حتى الآن'));
 return ListView.builder(padding:const EdgeInsets.all(16),itemCount:items.length,itemBuilder:(context,i){final e=items[i];final date=DateTime.fromMillisecondsSinceEpoch(e['time'] as int);return Card(color:Colors.white,child:ListTile(leading:Icon(Icons.notifications_active_outlined,color:e['read']==true?AppColors.textMutedDark:AppColors.turquoise),title:Text(e['title'].toString(),style:const TextStyle(color:AppColors.navy,fontWeight:FontWeight.bold)),subtitle:Text("${e['body']}\n${date.day}/${date.month}  ${date.hour}:${date.minute.toString().padLeft(2,'0')}",style:const TextStyle(color:AppColors.textMutedDark))));});
 })));
}
