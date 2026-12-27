import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/widgets/ride_chat_page.dart';

class CaptainArrivingPage extends StatefulWidget {
  const CaptainArrivingPage({super.key, required this.rideId, required this.captainName, required this.vehicle, required this.eta, required this.price, required this.rating, required this.destination, required this.vehicleType, this.plate = ''});
  final String rideId, captainName, vehicle, eta, price, destination, vehicleType, plate;
  final double rating;
  @override
  State<CaptainArrivingPage> createState() => _CaptainArrivingPageState();
}
class _CaptainArrivingPageState extends State<CaptainArrivingPage> {
  final map = MapController();
  bool ready = false;
  LatLng? last;
  LatLng? point(dynamic raw) => raw is Map && raw['lat'] is num && raw['lng'] is num ? LatLng((raw['lat'] as num).toDouble(),(raw['lng'] as num).toDouble()) : null;
  @override
  void dispose(){map.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor:Colors.white,body:SafeArea(child:StreamBuilder<DatabaseEvent>(
    stream:FirebaseDatabase.instance.ref('rideRequests/${widget.rideId}').onValue,
    builder:(context,snapshot){
      if(snapshot.hasError)return const Center(child:Text('تعذر متابعة الرحلة'));
      final d=snapshot.data?.snapshot.value;
      if(d is! Map)return const Center(child:CircularProgressIndicator());
      final status=d['status'];
      final captain=point(d['captainLocation']), pickup=point(d['pickup']), destination=point(d['destination']);
      final target=status=='in_progress'?destination:pickup;
      final center=captain??target??const LatLng(26.8,30.8);
      if(ready && captain!=null && captain!=last){last=captain;WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&ready)map.move(captain,15);});}
      final done=status=='completed'||status=='cancelled';
      final title=status=='accepted'?'الكابتن في الطريق إليك':status=='arrived'?'الكابتن وصل إلى موقعك':status=='in_progress'?'رحلتك جارية':status=='completed'?'وصلت بالسلامة':status=='cancelled'?'تم إلغاء الرحلة':'جاري متابعة الرحلة';
      return Column(children:[
        Expanded(child:Stack(children:[
          FlutterMap(mapController:map,options:MapOptions(initialCenter:center,initialZoom:15,onMapReady:(){ready=true;}),children:[
            TileLayer(urlTemplate:'https://maps.geoapify.com/v1/tile/dark-matter/{z}/{x}/{y}.png?apiKey=a8769512c31849feb34e29d5083b7ce9',userAgentPackageName:'com.example.yalla_go',maxNativeZoom:19),
            MarkerLayer(markers:[
              if(captain!=null)Marker(point:captain,width:48,height:48,child:CircleAvatar(backgroundColor:const Color(0xFF08B8C5),child:Icon(widget.vehicleType=='car'?Icons.directions_car:Icons.two_wheeler,color:Colors.white))),
              if(target!=null)Marker(point:target,width:44,height:44,child:const Icon(Icons.location_on,color:Colors.orange,size:44)),
            ]),
            RichAttributionWidget(attributions:const [TextSourceAttribution('OpenStreetMap contributors'),TextSourceAttribution('Geoapify')]),
          ]),
          Positioned(top:12,left:16,right:16,child:Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFF062B46),borderRadius:BorderRadius.circular(16)),child:AnimatedSwitcher(duration:const Duration(milliseconds:250),child:Text(title,key:ValueKey(title),textAlign:TextAlign.center,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:18))))),
        ])),
        Padding(padding:const EdgeInsets.all(20),child:Directionality(textDirection:TextDirection.rtl,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          ListTile(contentPadding:EdgeInsets.zero,leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(d['acceptedDriverName']?.toString()??widget.captainName,style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text('${d['acceptedVehicle']??widget.vehicle} • ${d['acceptedDriverPlate']??widget.plate}'),trailing:Text('${d['finalFare']??d['fixedPrice']??widget.price} ج')),
          Text(widget.destination),
          if(captain==null&&!done)const Text('في انتظار تحديث موقع الكابتن'),
          const SizedBox(height:12),
          if(!done)Row(children:[
            Expanded(child:OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>RideChatPage(rideId:widget.rideId,role:'rider'))),icon:const Icon(Icons.chat_bubble_outline),label:const Text('رسالة'))),
            const SizedBox(width:10),
            Expanded(child:FilledButton.icon(onPressed:()async{
              final id=d['acceptedDriverId'];
              String phone=d['acceptedDriverPhone']?.toString()??'';
              if(phone.isEmpty&&id!=null){try{phone=(await FirebaseDatabase.instance.ref('captains/$id/phone').get()).value?.toString()??'';}catch(_){}}
              if(context.mounted)await callRideContact(context,phone);
            },icon:const Icon(Icons.call),label:const Text('اتصال'))),
          ]),
          if(done)FilledButton(onPressed:()=>Navigator.popUntil(context,(r)=>r.isFirst),child:const Text('العودة للرئيسية')),
        ]))),
      ]);
    },
  )));
}
