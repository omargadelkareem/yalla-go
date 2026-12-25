import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../../../core/session/rider_session.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../trip/presentation/pages/captain_arriving_page.dart';

class TripHistoryPage extends StatelessWidget {
 const TripHistoryPage({super.key});
 String label(dynamic s)=>const {'accepted':'تم القبول','arrived':'وصل الكابتن','in_progress':'جارية','completed':'مكتملة','cancelled':'ملغاة','searching':'جاري البحث','expired':'انتهى البحث'}[s]??'غير محددة';
 String address(dynamic v)=>v is Map?v['name']?.toString()??'—':'—';
 @override
 Widget build(BuildContext context){
 final key=RiderSession.phoneKey;
 return Scaffold(backgroundColor:AppColors.background,appBar:AppBar(title:const Text('رحلاتي')),body:Directionality(textDirection:TextDirection.rtl,child:key==null?const Center(child:Text('سجل الدخول أولاً')):StreamBuilder<List<DataSnapshot>>(
 stream:Stream<int>.periodic(const Duration(seconds: 5), (i) => i).startWithHistory(key),
 builder:(context,s){
 if(s.hasError)return const Center(child:Text('تعذر تحميل سجل الرحلات، حاول لاحقاً'));
 if(!s.hasData)return const Center(child:CircularProgressIndicator());
 final rows=s.data!.where((e)=>e.value is Map && (e.value as Map)['riderPhoneKey']==key).toList();
 rows.sort((a,b)=>(((b.value as Map)['createdAt'] as num?)??0).compareTo(((a.value as Map)['createdAt'] as num?)??0));
 if(rows.isEmpty)return const Center(child:Text('لا توجد رحلات حتى الآن'));
 return ListView.builder(padding:const EdgeInsets.all(16),itemCount:rows.length,itemBuilder:(context,i){
 final d=rows[i].value as Map;final status=d['status'];final fare=d['finalFare']??d['fixedPrice']??d['indicativePrice']??'—';
 final date=DateTime.fromMillisecondsSinceEpoch((d['createdAt'] as num?)?.toInt()??0);
 return Card(color:Colors.white,margin:const EdgeInsets.only(bottom:12),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Row(children:[Icon(d['vehicleType']=='car'?Icons.directions_car:Icons.two_wheeler,color:AppColors.navy),const SizedBox(width:8),Expanded(child:Text(label(status),style:const TextStyle(color:AppColors.navy,fontWeight:FontWeight.bold))),Text('$fare ج',style:const TextStyle(color:AppColors.navy,fontWeight:FontWeight.bold,fontSize:18))]),
 const Divider(),Text('من: ${address(d['pickup'])}',style:const TextStyle(color:AppColors.textDark)),const SizedBox(height:8),Text('إلى: ${address(d['destination'])}',style:const TextStyle(color:AppColors.textDark)),const SizedBox(height:8),Text('${date.day}/${date.month}/${date.year} • ${d['distanceKm']??'—'} كم',style:const TextStyle(color:AppColors.textMutedDark)),
 if(['accepted','arrived','in_progress'].contains(status))TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CaptainArrivingPage(rideId:rows[i].key!,captainName:d['acceptedDriverName']?.toString()??'الكابتن',vehicle:d['acceptedVehicle']?.toString()??'',eta:'—',price:'$fare',rating:(d['acceptedDriverRating'] as num?)?.toDouble()??0,destination:address(d['destination']),vehicleType:d['vehicleType']?.toString()??''))),child:const Text('متابعة الرحلة')),
 ])));
 });
 })));
 }
}

extension _HistoryStream on Stream<int> {
 Stream<List<DataSnapshot>> startWithHistory(String key) async* {
   Future<List<DataSnapshot>> load() async {
     final ids=(GetStorage().read<List>('rideIds_$key')??[]).whereType<String>();
     return Future.wait(ids.map((id)=>FirebaseDatabase.instance.ref('rideRequests/$id').get()));
   }
   yield await load();
   await for(final _ in this){yield await load();}
 }
}
