import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/session/rider_session.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/notifications/ride_notifications.dart';
import '../../../support/presentation/pages/support_page.dart';
import '../../../notifications/presentation/pages/notifications_page.dart';
import '../../../history/presentation/pages/trip_history_page.dart';

class ProfilePage extends StatefulWidget{
 const ProfilePage({super.key});
 @override State<ProfilePage> createState()=>_ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage>{
 Future<void> edit() async{
 final controller=TextEditingController(text:RiderSession.name);
 final name=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:const Text('تعديل الاسم'),content:TextField(controller:controller,maxLength:80,decoration:const InputDecoration(labelText:'الاسم')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('إلغاء')),FilledButton(onPressed:(){final n=controller.text.trim();if(n.length>=3)Navigator.pop(c,n);},child:const Text('حفظ'))]));
 controller.dispose();
 if(name==null)return;
 final key=RiderSession.phoneKey,phone=RiderSession.phone;
 if(key==null||phone==null)return;
 try{await FirebaseDatabase.instance.ref('usersByPhone/$key').update({'name':name,'updatedAt':ServerValue.timestamp});await RiderSession.setUser(key:key,phoneNumber:phone,riderName:name);if(mounted)setState((){});}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر حفظ البيانات')));}
 }
 Widget tile(IconData icon,String title,VoidCallback action)=>Card(color:Colors.white,child:ListTile(leading:Icon(icon,color:AppColors.turquoise),title:Text(title,style:const TextStyle(color:AppColors.navy,fontWeight:FontWeight.w700)),trailing:const Icon(Icons.chevron_left,color:AppColors.navy),onTap:action));
 void open(Widget page)=>Navigator.push(context,MaterialPageRoute(builder:(_)=>page));
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:AppColors.background,appBar:AppBar(title:const Text('حسابي')),body:Directionality(textDirection:TextDirection.rtl,child:ListView(padding:const EdgeInsets.all(16),children:[
 Container(padding:const EdgeInsets.all(24),decoration:BoxDecoration(color:AppColors.navy,borderRadius:BorderRadius.circular(24)),child:Column(children:[const CircleAvatar(radius:36,backgroundColor:AppColors.turquoise,child:Icon(Icons.person,color:Colors.white,size:38)),const SizedBox(height:12),Text(RiderSession.name??'مستخدم Yalla Go',style:const TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.bold)),Text(RiderSession.phone??'',textDirection:TextDirection.ltr,style:const TextStyle(color:Colors.white70))])),
 const SizedBox(height:16),tile(Icons.edit_outlined,'تعديل البيانات',edit),tile(Icons.history,'رحلاتي',()=>open(const TripHistoryPage())),tile(Icons.notifications_outlined,'الإشعارات',()=>open(const NotificationsPage())),tile(Icons.support_agent,'المساعدة والدعم',()=>open(const SupportPage())),tile(Icons.privacy_tip_outlined,'سياسة الخصوصية',()=>open(const LegalPage(privacy:true))),tile(Icons.description_outlined,'شروط الاستخدام',()=>open(const LegalPage(privacy:false))),tile(Icons.info_outline,'عن التطبيق',()=>showAboutDialog(context:context,applicationName:'Yalla Go',applicationVersion:'1.0.0',children:const [Text('تطبيق لطلب الرحلات بالسيارة والموتوسيكل.') ])),tile(Icons.logout,'تسجيل الخروج',()async{
 final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('تسجيل الخروج'),content:const Text('هل تريد تسجيل الخروج؟'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('خروج'))]));
 if(yes!=true)return;RideNotifications.stop();await RiderSession.logout();if(mounted)Navigator.pushNamedAndRemoveUntil(context,AppRoutes.welcome,(_)=>false);
 }),const SizedBox(height:20),const Center(child:Text('Yalla Go • 1.0.0',style:TextStyle(color:AppColors.textMutedDark))),
 ])));
}
