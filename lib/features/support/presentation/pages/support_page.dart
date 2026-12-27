import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_colors.dart';

class SupportPage extends StatelessWidget {
 const SupportPage({super.key});
 static Future<void> contact(BuildContext context) async {
 try{
 final raw=(await FirebaseDatabase.instance.ref('appSettings/supportPhone').get()).value?.toString()??'';
 final phone=raw.replaceAll(RegExp(r'[^0-9+]'),'');
 if(phone.isEmpty||!await launchUrl(Uri(scheme:'tel',path:phone)))throw StateError('Unavailable');
 }catch(_){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('رقم الدعم غير متاح حالياً')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:AppColors.background,appBar:AppBar(title:const Text('المساعدة والدعم')),body:Directionality(textDirection:TextDirection.rtl,child:ListView(padding:const EdgeInsets.all(16),children:[
 const Text('كيف نقدر نساعدك؟',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold,color:AppColors.navy)),
 const SizedBox(height:16),
 Card(color:Colors.white,child:ListTile(leading:const Icon(Icons.support_agent,color:AppColors.turquoise),title:const Text('اتصل بالدعم',style:TextStyle(color:AppColors.navy)),onTap:()=>contact(context))),
 Card(color:Colors.white,child:ListTile(leading:const Icon(Icons.report_problem_outlined,color:AppColors.turquoise),title:const Text('الإبلاغ عن مشكلة',style:TextStyle(color:AppColors.navy)),subtitle:const Text('جهّز رقم الرحلة وتواصل مع الدعم'),onTap:()=>contact(context))),
 const SizedBox(height:16),const Text('الأسئلة الشائعة',style:TextStyle(fontWeight:FontWeight.bold,color:AppColors.navy,fontSize:18)),
 ...const {'كيف أطلب رحلة؟':'حدد نقطة الركوب والوجهة ثم اختر نوع المركبة وأكد الطلب.','كيف يتم حساب الأجرة؟':'تظهر الأجرة قبل تأكيد الطلب وفق المسافة ونوع المركبة.','كيف أتواصل مع الكابتن؟':'بعد قبول الرحلة يمكنك الاتصال أو إرسال رسالة من شاشة المتابعة.','أين أجد رحلاتي؟':'افتح رحلاتي من القائمة الرئيسية.'}.entries.map((e)=>Card(color:Colors.white,child:ExpansionTile(textColor:AppColors.navy,collapsedTextColor:AppColors.navy,title:Text(e.key),children:[Padding(padding:const EdgeInsets.all(16),child:Text(e.value,style:const TextStyle(color:AppColors.textDark)))]))),
 Card(color:Colors.white,child:ListTile(title:const Text('سياسة الخصوصية',style:TextStyle(color:AppColors.navy)),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const LegalPage(privacy:true))))),
 Card(color:Colors.white,child:ListTile(title:const Text('شروط الاستخدام',style:TextStyle(color:AppColors.navy)),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const LegalPage(privacy:false))))),
 ])));
}
class LegalPage extends StatelessWidget{
 const LegalPage({super.key,required this.privacy});final bool privacy;
 @override Widget build(BuildContext context){
 final sections=privacy?const {'البيانات التي نستخدمها':'الاسم ورقم الهاتف وموقع الركوب والوجهة وبيانات الرحلات والرسائل اللازمة لتقديم الخدمة.','استخدام البيانات':'نستخدم البيانات لتنسيق الرحلات وعرض الأجرة والتواصل والدعم.','مشاركة البيانات':'تظهر بيانات الاتصال ومعلومات الرحلة للطرف الآخر لتنسيق الرحلة. قد تستخدم خدمات الخرائط ومعالجة البيانات لتشغيل التطبيق.','أذونات الجهاز':'نطلب إذن الموقع لتحديد نقطة الركوب وإذن الإشعارات لعرض تحديثات الرحلة. يمكنك إدارة الأذونات من إعدادات الهاتف.','حقوقك':'يمكنك التواصل مع الدعم لطلب تصحيح بياناتك أو حذف حسابك وبياناتك، مع مراعاة الالتزامات القانونية.'}:const {'استخدام الخدمة':'يجب إدخال بيانات صحيحة واستخدام التطبيق بصورة قانونية ومحترمة.','الرحلات والأجرة':'راجع بيانات المركبة والكابتن والأجرة قبل بدء الرحلة.','السلامة':'التزم بقواعد المرور ولا تشارك بيانات حساسة في المحادثة. في الطوارئ تواصل مع الجهات المختصة.','الدعم':'تواصل مع الدعم عند وجود مشكلة في الرحلة أو الحساب.'};
 return Scaffold(backgroundColor:AppColors.background,appBar:AppBar(title:Text(privacy?'سياسة الخصوصية':'شروط الاستخدام')),body:Directionality(textDirection:TextDirection.rtl,child:ListView(padding:const EdgeInsets.all(20),children:[for(final e in sections.entries)...[Text(e.key,style:const TextStyle(color:AppColors.navy,fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(e.value,style:const TextStyle(color:AppColors.textDark,height:1.8)),const SizedBox(height:20)]])));
 }
}
