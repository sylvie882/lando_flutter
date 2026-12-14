// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../data/api_client.dart';

const _green = Color(0xFF168447);

class BasketPage extends StatefulWidget { const BasketPage({super.key, this.loadRemoteData = true}); final bool loadRemoteData; @override State<BasketPage> createState() => _BasketPageState(); }
class _BasketPageState extends State<BasketPage> {
  late Future<dynamic> _cart;
  @override void initState() { super.initState(); _cart = widget.loadRemoteData ? _load() : Future.value({'cart': {'items': []}, 'total': 0}); }
  Future<dynamic> _load() => ApiClient.instance.get('/cart');
  void _reload() => setState(() => _cart = _load());
  List<dynamic> _items(dynamic data) { if (data is! Map) return []; final cart=data['cart']; if(cart is Map && cart['items'] is List) return cart['items'] as List; if(data['items'] is List) return data['items'] as List; return []; }
  Future<void> _change(dynamic item,int quantity) async { try { await ApiClient.instance.put('/cart/items/${item['id']}',data:{'quantity':quantity}); _reload(); } catch(e) { _msg(ApiClient.instance.errorMessage(e)); } }
  void _msg(String s) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s))); }
  @override Widget build(BuildContext context) => Scaffold(appBar:AppBar(title:const Text('Your basket',style:TextStyle(fontWeight:FontWeight.w800)),actions:[IconButton(onPressed:_reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<dynamic>(future:_cart,builder:(context,s){
    if(s.connectionState==ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
    if(s.hasError) return _empty(Icons.cloud_off,'Unable to load basket',ApiClient.instance.errorMessage(s.error!));
    final data=s.data; final items=_items(data); if(items.isEmpty) return _empty(Icons.shopping_basket_outlined,'Your basket is empty','Browse the store and add items to get started.');
    final total=double.tryParse((data is Map?data['total']:0).toString())??0;
    return Column(children:[Expanded(child:ListView.separated(padding:const EdgeInsets.all(16),itemCount:items.length,separatorBuilder:(_,_)=>const Divider(height:22),itemBuilder:(context,i){
      final item=items[i] as Map; final p=item['product'] is Map?item['product'] as Map:{}; final qty=int.tryParse(item['quantity'].toString())??1; final price=double.tryParse((item['price']??p['price']??0).toString())??0;
      return Row(children:[Container(width:70,height:70,decoration:BoxDecoration(color:const Color(0xFFF0F3F0),borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.shopping_bag_outlined,color:_green)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((p['name']??'Product').toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),Text('KSh ${price.toStringAsFixed(0)}',style:const TextStyle(color:_green,fontWeight:FontWeight.w800)),Row(children:[IconButton(onPressed:()=>_change(item,qty-1),icon:const Icon(Icons.remove_circle_outline),visualDensity:VisualDensity.compact),Text('$qty'),IconButton(onPressed:()=>_change(item,qty+1),icon:const Icon(Icons.add_circle_outline),visualDensity:VisualDensity.compact),const Spacer(),TextButton(onPressed:()=>_change(item,0),child:const Text('Remove',style:TextStyle(color:Colors.red)))])]))]);
    })),SafeArea(top:false,child:Container(padding:const EdgeInsets.all(18),color:Colors.white,child:Column(children:[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal'),Text('KSh ${total.toStringAsFixed(2)}',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:18))]),if(total<100) Padding(padding:const EdgeInsets.only(top:8,bottom:10),child:Align(alignment:Alignment.centerLeft,child:Text('Minimum order KSh 100 · Add KSh ${(100-total).toStringAsFixed(0)} more. Checkout will try to top up your last item.',style:const TextStyle(fontSize:12,color:Color(0xFF9A5B13),fontWeight:FontWeight.w600)))),const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:() async { final done=await Navigator.push(context,MaterialPageRoute(builder:(_)=>const CheckoutPage())); if(done==true)_reload(); },child:const Text('Proceed to checkout')))])))]);
  }));
}
class CheckoutPage extends StatefulWidget { const CheckoutPage({super.key}); @override State<CheckoutPage> createState()=>_CheckoutPageState(); }
class _CheckoutPageState extends State<CheckoutPage>{
 final _name=TextEditingController(),_email=TextEditingController(),_phone=TextEditingController(),_address=TextEditingController(),_city=TextEditingController(text:'Nairobi'),_postal=TextEditingController(text:'00100'),_mpesa=TextEditingController(),_notes=TextEditingController(),_promo=TextEditingController();
 String _shipping='standard'; bool _busy=false; bool _signedIn=false; bool _sessionReady=false; List<dynamic> _addresses=[]; int? _selectedAddressId; String? _message,_checkoutId,_orderNumber; int? _orderId; bool _paid=false; bool _paymentFailed=false;
 @override void initState(){super.initState();_prepareSession();}
 Future<void> _prepareSession() async { _signedIn=await ApiClient.instance.isSignedIn; if(_signedIn){try{final data=await ApiClient.instance.get('/addresses');if(data is List){_addresses=data;if(_addresses.isNotEmpty){_selectedAddressId=int.tryParse(_addresses.first['id'].toString());}}}catch(_){}} if(mounted)setState(()=>_sessionReady=true);}
 @override void dispose(){for(final c in [_name,_email,_phone,_address,_city,_postal,_mpesa,_notes,_promo]){c.dispose();}super.dispose();}
 Future<void> _place() async{
  if(_mpesa.text.trim().isEmpty || (!_signedIn && [_name,_email,_phone,_address,_city,_postal].any((c)=>c.text.trim().isEmpty)) || (_signedIn && _selectedAddressId==null)){setState(()=>_message='Complete the required delivery and payment details.');return;}
  setState(()=>_busy=true);try{
   // Enforce the website's KSh 100 minimum before an order is created.
   final cartResponse=await ApiClient.instance.get('/cart');
   final cartRoot=cartResponse is Map && cartResponse['cart'] is Map ? cartResponse['cart'] as Map : cartResponse is Map ? cartResponse : const <dynamic,dynamic>{};
   final cartItems=cartRoot['items'] is List ? cartRoot['items'] as List : <dynamic>[];
   double cartSubtotal=0;
   for(final raw in cartItems){
    if(raw is! Map) continue;
    final product=raw['product'] is Map ? raw['product'] as Map : const <dynamic,dynamic>{};
    final price=double.tryParse((raw['price']??product['final_price']??product['discounted_price']??product['price']??0).toString())??0;
    final quantity=int.tryParse((raw['quantity']??0).toString())??0;
    cartSubtotal+=price*quantity;
   }
   if(cartSubtotal<100){
    if(cartItems.isEmpty) throw Exception('Your basket is empty. Add products before checkout.');
    final last=cartItems.last;
    if(last is! Map) throw Exception('Your basket must total at least KSh 100. Add another product.');
    final product=last['product'] is Map ? last['product'] as Map : const <dynamic,dynamic>{};
    final lineId=last['id'];
    final unitPrice=double.tryParse((last['price']??product['final_price']??product['discounted_price']??product['price']??0).toString())??0;
    final currentQuantity=int.tryParse((last['quantity']??0).toString())??0;
    if(lineId==null || unitPrice<=0 || currentQuantity<1) throw Exception('Your basket must total at least KSh 100. Add another product to continue.');
    final extraQuantity=((100-cartSubtotal)/unitPrice).ceil();
    final stock=int.tryParse((product['stock_quantity']??last['stock_quantity']??'').toString());
    if(stock!=null && stock>0 && currentQuantity+extraQuantity>stock) throw Exception('Not enough stock to reach KSh 100. Add another available product to continue.');
    await ApiClient.instance.put('/cart/items/$lineId',data:{'quantity':currentQuantity+extraQuantity});
    final refreshed=await ApiClient.instance.get('/cart');
    final refreshedRoot=refreshed is Map && refreshed['cart'] is Map ? refreshed['cart'] as Map : refreshed is Map ? refreshed : const <dynamic,dynamic>{};
    final refreshedItems=refreshedRoot['items'] is List ? refreshedRoot['items'] as List : <dynamic>[];
    var refreshedSubtotal=0.0;
    for(final raw in refreshedItems){
     if(raw is! Map) continue;
     final p=raw['product'] is Map ? raw['product'] as Map : const <dynamic,dynamic>{};
     final price=double.tryParse((raw['price']??p['final_price']??p['discounted_price']??p['price']??0).toString())??0;
     final quantity=int.tryParse((raw['quantity']??0).toString())??0;
     refreshedSubtotal+=price*quantity;
    }
    if(refreshedSubtotal<100) throw Exception('Your basket must total at least KSh 100. Add another product to continue.');
   }
   final checkoutData=<String,dynamic>{'payment_method':'mpesa','shipping_method':_shipping,'notes':_notes.text.trim()}; if(_promo.text.trim().isNotEmpty) checkoutData['promo_code']=_promo.text.trim().toUpperCase(); if(_signedIn){checkoutData['address_id']=_selectedAddressId;}else{checkoutData.addAll({'guest_name':_name.text.trim(),'guest_email':_email.text.trim(),'guest_phone':_phone.text.trim(),'guest_address_line_1':_address.text.trim(),'guest_city':_city.text.trim(),'guest_country':'Kenya','guest_postal_code':_postal.text.trim()});} final created=await ApiClient.instance.post('/checkout',data:checkoutData);
   final order=created is Map?created['order']:null;final id=order is Map?order['id']:null;_orderNumber=order is Map?order['order_number']?.toString():null; _orderId=int.tryParse(id.toString());
   if(id==null)throw Exception('Order created but no order identifier was returned.');
   final pay=await ApiClient.instance.post('/orders/$id/pay',data:{'payment_method':'mpesa','payment_details':{'phone_number':_mpesa.text.trim()}});
   _checkoutId=pay is Map?pay['checkout_request_id']?.toString():null;
   setState(()=>_message='M-Pesa request sent. Check your phone and enter your PIN. Payment confirmation comes from Safaricom.');
  }catch(e){setState(()=>_message=ApiClient.instance.errorMessage(e));}finally{if(mounted)setState(()=>_busy=false);}
 }
 Future<void> _check() async{if(_checkoutId==null)return;setState(()=>_busy=true);try{final r=await ApiClient.instance.get('/mpesa/query/$_checkoutId');final status=r is Map?(r['status']??'pending').toString():'pending';setState((){_paid=status=='completed';_paymentFailed=status=='failed';_message=status=='completed'?'Payment confirmed by Safaricom. Your order is being processed.':status=='failed'?'M-Pesa payment was not completed. You can try again.':'Payment is still pending. Complete the prompt on your phone and check again.';});}catch(e){setState(()=>_message=ApiClient.instance.errorMessage(e));}finally{if(mounted)setState(()=>_busy=false);}}
 Future<void> _retryPayment() async {if(_orderId==null)return;setState(()=>_busy=true);try{final r=await ApiClient.instance.post('/orders/$_orderId/pay',data:{'payment_method':'mpesa','payment_details':{'phone_number':_mpesa.text.trim()}});_checkoutId=r is Map?r['checkout_request_id']?.toString():null;setState(()=>_paymentFailed=false);setState(()=>_message='A new M-Pesa prompt has been sent. Enter your PIN.');}catch(e){setState(()=>_message=ApiClient.instance.errorMessage(e));}finally{if(mounted)setState(()=>_busy=false);}}
 Widget _field(String label,TextEditingController c,{TextInputType? type})=>Padding(padding:const EdgeInsets.only(bottom:11),child:TextField(controller:c,keyboardType:type,decoration:InputDecoration(labelText:label,filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none))));
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Checkout')),body:ListView(padding:const EdgeInsets.all(18),children:[
 Container(margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFFFFF5E8),borderRadius:BorderRadius.circular(12)),child:const Row(children:[Icon(Icons.local_offer_outlined,color:Color(0xFFB96A18)),SizedBox(width:9),Expanded(child:Text('Get 5% off your first order. Shop as a guest or create an account.',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:Color(0xFF704214))))])),
 const Text('Delivery details',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),const SizedBox(height:12),
 if(!_sessionReady) const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator())), if(_sessionReady && _signedIn) DropdownButtonFormField<int>(initialValue:_selectedAddressId,decoration:const InputDecoration(labelText:'Select delivery address'),items:_addresses.map((a)=>DropdownMenuItem<int>(value:int.tryParse(a['id'].toString()),child:Text('${a['label']??a['address_line_1']} • ${a['city']??''}',overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>_selectedAddressId=v)), if(_sessionReady && !_signedIn) ...[_field('Full name *',_name),_field('Email address *',_email,type:TextInputType.emailAddress),_field('Contact phone *',_phone,type:TextInputType.phone),_field('Delivery address *',_address),_field('Town / city *',_city),_field('Postal code *',_postal)],
 const Text('Delivery option',style:TextStyle(fontWeight:FontWeight.w800)),DropdownButtonFormField<String>(initialValue:_shipping,items:const[DropdownMenuItem(value:'standard',child:Text('Scheduled delivery')),DropdownMenuItem(value:'express',child:Text('Express delivery'))],onChanged:(v)=>setState(()=>_shipping=v??'standard')),
 const SizedBox(height:20),const Text('Payment method',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),const ListTile(contentPadding:EdgeInsets.zero,leading:Icon(Icons.phone_android,color:_green),title:Text('M-Pesa STK Push'),subtitle:Text('Enter your Safaricom number to receive a payment prompt.')),
  _field('Promo code (optional)',_promo),_field('M-Pesa phone number *',_mpesa,type:TextInputType.phone),_field('Order notes (optional)',_notes),
 if(_message!=null)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(_message!)),
 if(_checkoutId!=null && !_paid)OutlinedButton(onPressed:_busy?null:_check,child:const Text('Refresh payment status')),
 if(_paymentFailed)OutlinedButton(onPressed:_busy?null:_retryPayment,child:const Text('Try M-Pesa again')),
 if(_paid)FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_signedIn?OrderDetailPage(orderId:_orderId??0):TrackOrderPage(initialIdentifier:_orderNumber??'',initialEmail:_email.text.trim()))),child:Text(_signedIn?'View order':'Track guest order')),
 FilledButton(onPressed:_busy||_checkoutId!=null||_orderId!=null?null:_place,child:_busy?const CircularProgressIndicator():const Text('Place order & pay')),
 if(_orderNumber!=null)Text('Order: $_orderNumber',textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:24)
 ]));
}
class SignInPage extends StatefulWidget{const SignInPage({super.key});@override State<SignInPage> createState()=>_SignInPageState();}
class _SignInPageState extends State<SignInPage>{
 final _email=TextEditingController(),_password=TextEditingController();bool _busy=false;String? _error;
 @override void dispose(){_email.dispose();_password.dispose();super.dispose();}
 Future<void> _login()async{setState(()=>_busy=true);try{final identifier=_email.text.trim();final credentials=<String,dynamic>{if(identifier.contains('@'))'email':identifier else 'phone':identifier,'password':_password.text};final r=await ApiClient.instance.post('/login',data:credentials);if(r is Map&&r['token']!=null){await ApiClient.instance.saveToken(r['token'].toString());if(mounted)Navigator.pop(context,true);}else{setState(()=>_error='The server did not return a sign-in token.');}}catch(e){setState(()=>_error=ApiClient.instance.errorMessage(e));}finally{if(mounted)setState(()=>_busy=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Sign in')),body:ListView(padding:const EdgeInsets.all(22),children:[const Icon(Icons.account_circle_outlined,color:_green,size:62),const SizedBox(height:16),const Text('Welcome back',textAlign:TextAlign.center,style:TextStyle(fontSize:24,fontWeight:FontWeight.w900)),const SizedBox(height:22),TextField(controller:_email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email address or phone number',border:OutlineInputBorder())),const SizedBox(height:12),TextField(controller:_password,obscureText:true,decoration:const InputDecoration(labelText:'Password',border:OutlineInputBorder())),if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.red)),const SizedBox(height:14),FilledButton(onPressed:_busy?null:_login,child:_busy?const CircularProgressIndicator():const Text('Sign in')),TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ForgotPasswordPage())),child:const Text('Forgot password?')),TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RegisterPage())),child:const Text('Create a new account'))]));
}
class AccountPage extends StatelessWidget {
  const AccountPage({super.key, this.loadRemoteData = true});
  final bool loadRemoteData;

  Future<void> _deleteAccount(BuildContext context) async {
    final confirmationController = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your Lando account?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This action cannot be undone. Your profile and account-only data will be deleted. Order and payment records may be retained where required by law. Type DELETE to confirm.'),
            const SizedBox(height: 16),
            TextField(
              controller: confirmationController,
              obscureText: false,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Type DELETE',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, confirmationController.text.trim()),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    confirmationController.dispose();
    if (password == null) return;
    if (password.trim() != 'DELETE') {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type DELETE to confirm account deletion.')),
      );
      return;
    }

    try {
      await ApiClient.instance.delete(
        '/user/account',
        data: {'confirmation': password},
      );
      await ApiClient.instance.clearToken();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your Lando account has been deleted.')),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AccountPage()),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiClient.instance.errorMessage(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My account')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FutureBuilder<bool>(
          future: loadRemoteData ? ApiClient.instance.isSignedIn : Future.value(false),
          builder: (context, snapshot) {
            final signedIn = snapshot.data == true;
            return Column(
              children: [
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person, color: _green)),
                    title: Text(signedIn ? 'Your account' : 'Sign in to your account'),
                    subtitle: const Text('Manage your shopping and orders'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      if (!signedIn) {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => const SignInPage()));
                      }
                    },
                  ),
                ),
                if (signedIn)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
                      title: const Text('Delete account', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Permanently delete your Lando account'),
                      onTap: () => _deleteAccount(context),
                    ),
                  ),
              ],
            );
          },
        ),
        _link(context, Icons.receipt_long, 'My orders', const OrdersPage()),
        _link(context, Icons.location_on_outlined, 'Delivery addresses', const AddressesPage()),
        _link(context, Icons.favorite_border, 'Wishlist', const WishlistPage()),
        _link(context, Icons.local_shipping_outlined, 'Track an order', const TrackOrderPage()),
        _link(context, Icons.local_offer_outlined, 'Deals & promotions', const PromotionsPage()),
        _link(context, Icons.help_outline, 'Customer support', const SupportPage()),
        _link(context, Icons.autorenew, 'Subscriptions', const SubscriptionsPage()),
        _link(context, Icons.notifications_none, 'Notifications', const NotificationsPage()),
        OutlinedButton.icon(
          onPressed: () async {
            try { await ApiClient.instance.post('/logout'); } catch (_) {}
            await ApiClient.instance.clearToken();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Signed out')));
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    ),
  );

  Widget _link(BuildContext context, IconData icon, String title, Widget page) =>
    Card(
      child: ListTile(
        leading: Icon(icon, color: _green),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      ),
    );
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});
  @override State<OrdersPage> createState()=>_OrdersPageState();
}
class _OrdersPageState extends State<OrdersPage> {
  late Future<dynamic> _future;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/orders',query:{'per_page':30});}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('My orders')),
    body:FutureBuilder<dynamic>(
      future:_future,
      builder:(context,snapshot){
        if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return _empty(Icons.lock_outline,'Sign in to view orders',ApiClient.instance.errorMessage(snapshot.error!));
        final data=snapshot.data;
        final rows=data is Map?(data['data'] as List? ?? []):(data is List?data:[]);
        if(rows.isEmpty)return _empty(Icons.receipt_long,'No orders yet','Your purchases will appear here.');
        return ListView.builder(
          itemCount:rows.length,
          itemBuilder:(context,index){
            final order=rows[index] as Map;
            return Card(
              margin:const EdgeInsets.all(8),
              child:ListTile(
                onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OrderDetailPage(orderId:int.tryParse(order['id'].toString())??0))),
                title:Text(order['order_number']?.toString()??'Order'),
                subtitle:Text('${order['status']??'pending'} • ${order['payment_status']??'pending'}'),
                trailing:Text('KSh ${order['total']??''}',style:const TextStyle(color:_green,fontWeight:FontWeight.w800)),
              ),
            );
          },
        );
      },
    ),
  );
}
class WishlistPage extends StatefulWidget{const WishlistPage({super.key,this.loadRemoteData=true});final bool loadRemoteData;@override State<WishlistPage> createState()=>_WishlistPageState();}
class _WishlistPageState extends State<WishlistPage>{late Future<dynamic> _f;@override void initState(){super.initState();_f=widget.loadRemoteData?ApiClient.instance.get('/wishlist'):Future.value([]);}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Wishlist')),body:FutureBuilder<dynamic>(future:_f,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return _empty(Icons.lock_outline,'Sign in to view saved products',ApiClient.instance.errorMessage(s.error!));final rows=s.data is Map?(s.data['data'] as List? ?? s.data['wishlist'] as List? ?? []):(s.data is List?s.data:[]);if(rows.isEmpty)return _empty(Icons.favorite_border,'Nothing saved yet','Products you save will appear here.');return ListView(children:rows.map<Widget>((e)=>ListTile(title:Text((e is Map?(e['product']?['name']??e['name']):'Saved product').toString()))).toList());}));}
class AddressesPage extends StatefulWidget {
  const AddressesPage({super.key});
  @override State<AddressesPage> createState()=>_AddressesPageState();
}
class _AddressesPageState extends State<AddressesPage>{
  late Future<dynamic> _future;
  @override void initState(){super.initState();_future=_load();}
  Future<dynamic> _load()=>ApiClient.instance.get('/addresses');
  void _refresh()=>setState(()=>_future=_load());
  Future<void> _addAddress() async {
    final fields=<String,TextEditingController>{
      'label':TextEditingController(text:'Home'),
      'contact_name':TextEditingController(),
      'contact_phone':TextEditingController(),
      'address_line_1':TextEditingController(),
      'address_line_2':TextEditingController(),
      'city':TextEditingController(text:'Nairobi'),
      'state':TextEditingController(text:'Nairobi County'),
      'country':TextEditingController(text:'Kenya'),
      'postal_code':TextEditingController(text:'00100'),
    };
    final formKey=GlobalKey<FormState>();
    final saved=await showDialog<bool>(
      context:context,
      builder:(dialogContext)=>AlertDialog(
        title:const Text('Add delivery address'),
        content:SizedBox(
          width:420,
          child:Form(
            key:formKey,
            child:SingleChildScrollView(
              child:Column(
                mainAxisSize:MainAxisSize.min,
                children:fields.entries.map((entry){
                  final requiredField=!['address_line_2'].contains(entry.key);
                  return Padding(
                    padding:const EdgeInsets.only(bottom:9),
                    child:TextFormField(
                      controller:entry.value,
                      decoration:InputDecoration(labelText:entry.key.replaceAll('_',' ')),
                      validator:(value)=>requiredField&&(value==null||value.trim().isEmpty)?'Required':null,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Cancel')),
          FilledButton(onPressed:()=>Navigator.pop(dialogContext,formKey.currentState!.validate()),child:const Text('Save address')),
        ],
      ),
    );
    if(saved==true){
      try{
        final payload=<String,dynamic>{};
        for(final entry in fields.entries){payload[entry.key]=entry.value.text.trim();}
        payload['is_default']=false;
        await ApiClient.instance.post('/addresses',data:payload);
        _refresh();
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Address saved')));
      }catch(e){
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));
      }
    }
    for(final controller in fields.values){controller.dispose();}
  }
  Future<void> _setDefault(dynamic address) async {try{await ApiClient.instance.post('/addresses/${address['id']}/default');_refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));}}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Delivery addresses'),actions:[IconButton(onPressed:_refresh,icon:const Icon(Icons.refresh))]),
    floatingActionButton:FloatingActionButton.extended(onPressed:_addAddress,backgroundColor:_green,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('Add address')),
    body:FutureBuilder<dynamic>(future:_future,builder:(context,s){
      if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return _empty(Icons.lock_outline,'Sign in to manage addresses',ApiClient.instance.errorMessage(s.error!));
      final rows=s.data is List?s.data as List:[];
      if(rows.isEmpty)return _empty(Icons.location_on_outlined,'No saved addresses','Add your first delivery address.');
      return ListView.builder(padding:const EdgeInsets.all(12),itemCount:rows.length,itemBuilder:(context,index){
        final a=rows[index] as Map;final isDefault=a['is_default']==true;
        return Card(child:ListTile(
          leading:const Icon(Icons.location_on,color:_green),
          title:Text(a['label']?.toString()??'Address',style:const TextStyle(fontWeight:FontWeight.w800)),
          subtitle:Text('${a['contact_name']??''} • ${a['address_line_1']??''}, ${a['city']??''}\n${a['contact_phone']??''}'),
          isThreeLine:true,
          trailing:isDefault?const Icon(Icons.check_circle,color:_green):TextButton(onPressed:()=>_setDefault(a),child:const Text('Set default')),
        ));
      });
    }),
  );
}
class TrackOrderPage extends StatefulWidget {
  const TrackOrderPage({super.key, this.initialIdentifier = '', this.initialEmail = ''});
  final String initialIdentifier;
  final String initialEmail;
  @override State<TrackOrderPage> createState()=>_TrackOrderPageState();
}
class _TrackOrderPageState extends State<TrackOrderPage> {
  final _id=TextEditingController();
  final _email=TextEditingController();
  dynamic _result;
  String? _error;
  bool _busy=false;
  @override void initState(){super.initState();_id.text=widget.initialIdentifier;_email.text=widget.initialEmail;}
  Future<void> _track()async{
    if(_id.text.trim().isEmpty||_email.text.trim().isEmpty){setState(()=>_error='Enter your order or tracking number and checkout email.');return;}
    setState(()=>_busy=true);
    try{
      final identifier=_id.text.trim();
      final key=identifier.startsWith('ORD-')?'order_number':'tracking_number';
      _result=await ApiClient.instance.post('/track-order',data:{key:identifier,'email':_email.text.trim()});
      _error=null;
    }catch(e){_error=ApiClient.instance.errorMessage(e);}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override void dispose(){_id.dispose();_email.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Track your order')),
    body:ListView(padding:const EdgeInsets.all(18),children:[
      const Text('Enter the order or tracking number and the email used at checkout.'),
      const SizedBox(height:12),
      TextField(controller:_id,decoration:const InputDecoration(labelText:'Order or tracking number',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextField(controller:_email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Checkout email',border:OutlineInputBorder())),
      const SizedBox(height:12),
      FilledButton(onPressed:_busy?null:_track,child:_busy?const CircularProgressIndicator():const Text('Track order')),
      if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.red)),
      if(_result!=null)Card(child:Padding(padding:const EdgeInsets.all(14),child:Text(_result.toString()))),
    ]),
  );
}
class SupportPage extends StatefulWidget {
  const SupportPage({super.key});
  @override State<SupportPage> createState()=>_SupportPageState();
}
class _SupportPageState extends State<SupportPage>{
  late Future<dynamic> _future;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/support/tickets');}
  void _refresh()=>setState(()=>_future=ApiClient.instance.get('/support/tickets'));
  Future<void> _createTicket()async{
    final subject=TextEditingController(),description=TextEditingController();
    String category='other',priority='medium';
    final result=await showDialog<bool>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,setDialogState)=>AlertDialog(
      title:const Text('Create support ticket'),
      content:SizedBox(width:420,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:subject,decoration:const InputDecoration(labelText:'Subject')),
        TextField(controller:description,minLines:3,maxLines:5,decoration:const InputDecoration(labelText:'Describe the issue')),
        DropdownButtonFormField<String>(initialValue:category,decoration:const InputDecoration(labelText:'Category'),items:const[DropdownMenuItem(value:'order',child:Text('Order')),DropdownMenuItem(value:'delivery',child:Text('Delivery')),DropdownMenuItem(value:'product',child:Text('Product')),DropdownMenuItem(value:'payment',child:Text('Payment')),DropdownMenuItem(value:'account',child:Text('Account')),DropdownMenuItem(value:'other',child:Text('Other'))],onChanged:(v)=>setDialogState(()=>category=v??'other')),
        DropdownButtonFormField<String>(initialValue:priority,decoration:const InputDecoration(labelText:'Priority'),items:const[DropdownMenuItem(value:'low',child:Text('Low')),DropdownMenuItem(value:'medium',child:Text('Medium')),DropdownMenuItem(value:'high',child:Text('High')),DropdownMenuItem(value:'urgent',child:Text('Urgent'))],onChanged:(v)=>setDialogState(()=>priority=v??'medium')),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(dialogContext,subject.text.trim().isNotEmpty&&description.text.trim().isNotEmpty),child:const Text('Submit'))],
    )));
    if(result==true){
      try{await ApiClient.instance.post('/support/tickets',data:{'subject':subject.text.trim(),'description':description.text.trim(),'category':category,'priority':priority});_refresh();}
      catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));}
    }
    subject.dispose();description.dispose();
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Customer support'),actions:[IconButton(onPressed:_refresh,icon:const Icon(Icons.refresh))]),
    floatingActionButton:FloatingActionButton.extended(onPressed:_createTicket,backgroundColor:_green,foregroundColor:Colors.white,icon:const Icon(Icons.add),label:const Text('New ticket')),
    body:FutureBuilder<dynamic>(future:_future,builder:(context,s){
      if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return _empty(Icons.lock_outline,'Sign in to contact support',ApiClient.instance.errorMessage(s.error!));
      final data=s.data;final rows=data is Map?(data['data'] as List? ?? []):(data is List?data:[]);
      if(rows.isEmpty)return _empty(Icons.support_agent,'How can we help?','Create a support ticket and our team can follow up.');
      return ListView.builder(itemCount:rows.length,itemBuilder:(context,index){
        final ticket=rows[index] as Map;
        return Card(margin:const EdgeInsets.fromLTRB(12,6,12,6),child:ListTile(
          title:Text(ticket['subject']?.toString()??'Support request',style:const TextStyle(fontWeight:FontWeight.w800)),
          subtitle:Text('${ticket['category']??'other'} • ${ticket['status']??'open'}'),
          trailing:const Icon(Icons.chevron_right),
          onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>TicketDetailPage(ticketId:int.tryParse(ticket['id'].toString())??0))).then((_)=>_refresh()),
        ));
      });
    }),
  );
}
class TicketDetailPage extends StatefulWidget{
  const TicketDetailPage({super.key,required this.ticketId});
  final int ticketId;
  @override State<TicketDetailPage> createState()=>_TicketDetailPageState();
}
class _TicketDetailPageState extends State<TicketDetailPage>{
  late Future<dynamic> _future;
  final _message=TextEditingController();
  bool _busy=false;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/support/tickets/${widget.ticketId}');}
  @override void dispose(){_message.dispose();super.dispose();}
  Future<void> _send()async{if(_message.text.trim().isEmpty)return;setState(()=>_busy=true);try{await ApiClient.instance.post('/support/tickets/${widget.ticketId}/messages',data:{'message':_message.text.trim()});_message.clear();setState(()=>_future=ApiClient.instance.get('/support/tickets/${widget.ticketId}'));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));}finally{if(mounted)setState(()=>_busy=false);}}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Support conversation')),body:FutureBuilder<dynamic>(future:_future,builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError)return _empty(Icons.cloud_off,'Unable to load ticket',ApiClient.instance.errorMessage(s.error!));
    final ticket=s.data is Map?s.data as Map:{};final messages=ticket['messages'] is List?ticket['messages'] as List:[];
    return Column(children:[
      Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(ticket['subject']?.toString()??'Support request',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900)),Text('Status: ${ticket['status']??'open'}')])),
      Expanded(child:ListView(padding:const EdgeInsets.all(14),children:[Text(ticket['description']?.toString()??''),const Divider(),...messages.map<Widget>((m)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(m['message']?.toString()??''))))])),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:_message,decoration:const InputDecoration(hintText:'Write a reply',border:OutlineInputBorder()))),IconButton(onPressed:_busy?null:_send,icon:const Icon(Icons.send,color:_green))]))),
    ]);
  }));
}
class NotificationsPage extends StatefulWidget{const NotificationsPage({super.key});@override State<NotificationsPage> createState()=>_NotificationsPageState();}
class _NotificationsPageState extends State<NotificationsPage>{late Future<dynamic> _f;@override void initState(){super.initState();_f=ApiClient.instance.get('/notifications');}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Notifications')),body:FutureBuilder<dynamic>(future:_f,builder:(c,s){if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());if(s.hasError)return _empty(Icons.lock_outline,'Sign in to view notifications',ApiClient.instance.errorMessage(s.error!));final rows=s.data is Map?(s.data['data'] as List? ?? []):(s.data is List?s.data:[]);if(rows.isEmpty)return _empty(Icons.notifications_none,'You are all caught up','Order updates will appear here.');return ListView(children:rows.map<Widget>((e)=>ListTile(leading:const Icon(Icons.notifications,color:_green),title:Text(e['title']?.toString()??'Update'),subtitle:Text(e['message']?.toString()??''))).toList());}));}
Widget _empty(IconData i,String t,String d)=>Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(i,size:52,color:_green),const SizedBox(height:12),Text(t,textAlign:TextAlign.center,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w900)),const SizedBox(height:6),Text(d,textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54))])));

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.productId});
  final int productId;
  @override State<ProductDetailPage> createState()=>_ProductDetailPageState();
}
class _ProductDetailPageState extends State<ProductDetailPage>{
  late Future<dynamic> _future;
  bool _busy=false;
  bool _inWishlist=false;
  int _quantity=1;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/products/${widget.productId}');_loadWishlistStatus();}
  Future<void> _loadWishlistStatus() async { try { final r=await ApiClient.instance.get('/wishlist/check/${widget.productId}'); final data=r is Map && r['data'] is Map ? r['data'] as Map : r; if(mounted)setState(()=>_inWishlist=data is Map && (data['in_wishlist']==true || data['is_in_wishlist']==true)); } catch (_) {} }
  Future<void> _action(String path,{Object? data})async{setState(()=>_busy=true);try{await ApiClient.instance.post(path,data:data);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Done')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));}finally{if(mounted)setState(()=>_busy=false);}}
  Future<void> _addToBasket(Map product) async {
    setState(()=>_busy=true);
    try {
      final price=double.tryParse((product['final_price']??product['discounted_price']??product['price']??0).toString())??0;
      final stock=int.tryParse((product['stock_quantity']??'').toString());
      final quantity=await ApiClient.instance.addProductToCart(productId:widget.productId,unitPrice:price,stockQuantity:stock,requestedQuantity:_quantity);
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(
        quantity>1?'$quantity × ${product['name']??'Product'} added to meet the KSh 100 minimum.':'Added to basket',
      )));
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));
    } finally { if(mounted)setState(()=>_busy=false); }
  }
  Future<void> _toggleWishlist() async {
    setState(()=>_busy=true);
    try {
      if(_inWishlist){await ApiClient.instance.delete('/wishlist/${widget.productId}');}
      else {await ApiClient.instance.post('/wishlist/${widget.productId}');}
      if(mounted)setState(()=>_inWishlist=!_inWishlist);
    } catch(e) {
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));
    } finally {if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Product details')),body:FutureBuilder<dynamic>(future:_future,builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError)return _empty(Icons.cloud_off,'Unable to load product',ApiClient.instance.errorMessage(s.error!));
    final root=s.data;final p=root is Map?(root['product'] is Map?root['product']:root):{};final image=(p['image_url']??p['thumbnail_url']??p['image']??p['thumbnail'])?.toString();final name=(p['name']??'Product').toString();final price=(p['discounted_price']??p['price']??0).toString();
    return ListView(padding:const EdgeInsets.all(18),children:[
      AspectRatio(aspectRatio:1,child:Container(color:const Color(0xFFF0F3F0),child:image==null?const Icon(Icons.image_outlined,size:70,color:Colors.black26):InteractiveViewer(minScale:1,maxScale:3,child:Image.network(image.startsWith('http')?image:'https://api.hypermarket.co.ke/storage/${image.replaceFirst(RegExp(r'^/'), '')}',fit:BoxFit.contain,errorBuilder:(c,e,st)=>const Icon(Icons.image_not_supported_outlined,size:60))))),
      const SizedBox(height:18),Text(name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text('KSh $price',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900,color:_green)),
      if(p['description']!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(p['description'].toString())),
      const SizedBox(height:14),Row(children:[const Text('Quantity',style:TextStyle(fontWeight:FontWeight.w700)),const Spacer(),IconButton(onPressed:_quantity>1?()=>setState(()=>_quantity--):null,icon:const Icon(Icons.remove_circle_outline)),Text('$_quantity',style:const TextStyle(fontWeight:FontWeight.w800)),IconButton(onPressed:()=>setState(()=>_quantity++),icon:const Icon(Icons.add_circle_outline))]),
      const SizedBox(height:18),FilledButton.icon(onPressed:_busy?null:()=>_addToBasket(p),icon:const Icon(Icons.add_shopping_cart),label:const Text('Add to basket')),
      OutlinedButton.icon(onPressed:_busy?null:_toggleWishlist,icon:Icon(_inWishlist?Icons.favorite:Icons.favorite_border,color:_inWishlist?Colors.red:null),label:Text(_inWishlist?'Remove from wishlist':'Save to wishlist')),
      const SizedBox(height:18),const Text('Customer reviews',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
      FutureBuilder<dynamic>(future:ApiClient.instance.get('/products/${widget.productId}/reviews'),builder:(c,r){if(r.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();if(r.hasError)return const Text('Reviews are currently unavailable.');final rows=r.data is Map?(r.data['data'] as List? ?? []):(r.data is List?r.data:[]);if(rows.isEmpty)return const Text('No reviews yet.');return Column(children:rows.take(8).map<Widget>((e)=>ListTile(contentPadding:EdgeInsets.zero,title:Text(e['title']?.toString()??e['user']?['name']?.toString()??'Customer'),subtitle:Text(e['comment']?.toString()??e['review']?.toString()??''))).toList());}),
       const SizedBox(height:22),const Text('You may also like',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
       FutureBuilder<dynamic>(future:ApiClient.instance.get('/products/${widget.productId}/related'),builder:(c,r){
         if(r.connectionState==ConnectionState.waiting)return const LinearProgressIndicator();
         final payload=r.data;
         final rows=payload is Map?(payload['data'] is List?payload['data'] as List:payload['products'] is List?payload['products'] as List:<dynamic>[]):payload is List?payload:<dynamic>[];
         if(rows.isEmpty)return const SizedBox.shrink();
         return Column(children:rows.take(6).whereType<Map>().map<Widget>((item){
           final relatedId=int.tryParse(item['id']?.toString()??'');
           return ListTile(contentPadding:EdgeInsets.zero,title:Text((item['name']??'Product').toString()),subtitle:Text('KSh ${item['final_price']??item['discounted_price']??item['price']??''}'),trailing:const Icon(Icons.chevron_right),onTap:relatedId==null?null:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ProductDetailPage(productId:relatedId))));
         }).toList());
       }),
    ]);
  }));
}

class RegisterPage extends StatefulWidget { const RegisterPage({super.key}); @override State<RegisterPage> createState()=>_RegisterPageState(); }
class _RegisterPageState extends State<RegisterPage>{
 final _name=TextEditingController(),_email=TextEditingController(),_phone=TextEditingController(),_password=TextEditingController(),_confirm=TextEditingController();bool _busy=false;String? _error;
 @override void dispose(){for(final c in [_name,_email,_phone,_password,_confirm]){c.dispose();}super.dispose();}
 Future<void> _register()async{
  if([_name,_email,_phone,_password,_confirm].any((c)=>c.text.trim().isEmpty)){setState(()=>_error='Complete all fields.');return;}
  if(_password.text!=_confirm.text){setState(()=>_error='Passwords do not match.');return;}
  setState(()=>_busy=true);try{
   final r=await ApiClient.instance.post('/register',data:{'name':_name.text.trim(),'email':_email.text.trim(),'phone':_phone.text.trim(),'password':_password.text,'password_confirmation':_confirm.text,'role':'customer'});
   if(r is Map&&r['token']!=null){await ApiClient.instance.saveToken(r['token'].toString());if(mounted)Navigator.pop(context,true);}else{setState(()=>_error='Account created, but no sign-in token was returned.');}
  }catch(e){setState(()=>_error=ApiClient.instance.errorMessage(e));}finally{if(mounted)setState(()=>_busy=false);}
 }
 Widget _field(String label,TextEditingController c,{bool secret=false,TextInputType? type})=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:c,obscureText:secret,keyboardType:type,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder())));
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Create account')),body:ListView(padding:const EdgeInsets.all(22),children:[const Text('Join Lando Hypermarket',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900)),const SizedBox(height:18),_field('Full name',_name),_field('Email address',_email,type:TextInputType.emailAddress),_field('Phone number',_phone,type:TextInputType.phone),_field('Password (8+ characters, upper/lowercase, number & symbol)',_password,secret:true),_field('Confirm password',_confirm,secret:true),if(_error!=null)Padding(padding:const EdgeInsets.only(bottom:10),child:Text(_error!,style:const TextStyle(color:Colors.red))),FilledButton(onPressed:_busy?null:_register,child:_busy?const CircularProgressIndicator():const Text('Create account'))]));
}

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({super.key,required this.orderId});
  final int orderId;
  @override State<OrderDetailPage> createState()=>_OrderDetailPageState();
}
class _OrderDetailPageState extends State<OrderDetailPage>{
  late Future<dynamic> _future;
  bool _busy=false;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/orders/${widget.orderId}');}
  Future<void> _cancel()async{
    setState(()=>_busy=true);
    try{await ApiClient.instance.post('/orders/${widget.orderId}/cancel');setState(()=>_future=ApiClient.instance.get('/orders/${widget.orderId}'));if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Order cancellation requested')));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Order details')),body:FutureBuilder<dynamic>(future:_future,builder:(context,s){
    if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
    if(s.hasError)return _empty(Icons.cloud_off,'Unable to load order',ApiClient.instance.errorMessage(s.error!));
    final root=s.data;final order=root is Map?(root['order'] is Map?root['order']:root):{};final items=order['items'] is List?order['items'] as List:[];
    final canCancel=['pending','confirmed'].contains(order['status']);
    return ListView(padding:const EdgeInsets.all(16),children:[
      Text(order['order_number']?.toString()??'Order',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
      const SizedBox(height:8),Text('Order status: ${order['status']??'pending'}'),Text('Payment: ${order['payment_status']??'pending'}'),
      const SizedBox(height:12),Text('Tracking: ${order['tracking_number']??root['tracking_info']??'Not available'}'),
      const Divider(height:28),const Text('Items',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
      ...items.map<Widget>((item){final p=item['product'] is Map?item['product'] as Map:{};return ListTile(contentPadding:EdgeInsets.zero,title:Text(p['name']?.toString()??'Product'),subtitle:Text('Quantity: ${item['quantity']??1}'),trailing:Text('KSh ${item['total']??item['price']??''}'));}),
      const Divider(height:28),_orderLine('Subtotal',order['subtotal']),_orderLine('Delivery',order['shipping_fee']),_orderLine('Discount',order['discount']),_orderLine('Total',order['total'],bold:true),
      if(canCancel)Padding(padding:const EdgeInsets.only(top:18),child:OutlinedButton(onPressed:_busy?null:_cancel,style:OutlinedButton.styleFrom(foregroundColor:Colors.red),child:_busy?const CircularProgressIndicator():const Text('Cancel order'))),
    ]);
  }));
}
Widget _orderLine(String label,dynamic amount,{bool bold=false})=>Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(label,style:TextStyle(fontWeight:bold?FontWeight.w900:FontWeight.normal)),Text('KSh ${amount??0}',style:TextStyle(fontWeight:bold?FontWeight.w900:FontWeight.normal,color:bold?_green:null))]));

class SubscriptionsPage extends StatefulWidget{const SubscriptionsPage({super.key});@override State<SubscriptionsPage> createState()=>_SubscriptionsPageState();}
class _SubscriptionsPageState extends State<SubscriptionsPage>{
 late Future<dynamic> _future;
 @override void initState(){super.initState();_future=ApiClient.instance.get('/subscriptions');}
 void _refresh()=>setState(()=>_future=ApiClient.instance.get('/subscriptions'));
 Future<void> _act(dynamic item,String action)async{try{await ApiClient.instance.post('/subscriptions/${item['id']}/$action');_refresh();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(ApiClient.instance.errorMessage(e))));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Subscriptions'),actions:[IconButton(onPressed:_refresh,icon:const Icon(Icons.refresh))]),body:FutureBuilder<dynamic>(future:_future,builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return _empty(Icons.lock_outline,'Sign in to manage subscriptions',ApiClient.instance.errorMessage(s.error!));
  final data=s.data;final rows=data is Map?(data['data'] as List? ?? []):(data is List?data:[]);
  if(rows.isEmpty)return _empty(Icons.autorenew,'No subscriptions yet','Your recurring orders will appear here.');
  return ListView.builder(itemCount:rows.length,itemBuilder:(context,index){final item=rows[index] as Map;final status=(item['status']??'active').toString();final id=item['id'];
   return Card(margin:const EdgeInsets.all(10),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(item['name']?.toString()??'Recurring order',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:16)),
    Text('Frequency: ${item['frequency']??'monthly'} • Status: $status'),
    Text('Next delivery: ${item['next_delivery_date']??'Not scheduled'}'),
    Wrap(spacing:6,children:[
     if(status=='active')TextButton(onPressed:()=>_act(item,'pause'),child:const Text('Pause')),
     if(status=='paused')TextButton(onPressed:()=>_act(item,'resume'),child:const Text('Resume')),
     if(status=='active')TextButton(onPressed:()=>_act(item,'skip'),child:const Text('Skip next')),
     if(status!='cancelled')TextButton(onPressed:()=>_act(item,'cancel'),style:TextButton.styleFrom(foregroundColor:Colors.red),child:const Text('Cancel')),
     TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>SubscriptionHistoryPage(subscriptionId:int.tryParse(id.toString())??0))),child:const Text('History')),
    ]),
   ])));
  });
 }));
}
class SubscriptionHistoryPage extends StatefulWidget {
  const SubscriptionHistoryPage({super.key,required this.subscriptionId});
  final int subscriptionId;
  @override State<SubscriptionHistoryPage> createState()=>_SubscriptionHistoryPageState();
}
class _SubscriptionHistoryPageState extends State<SubscriptionHistoryPage> {
  late Future<dynamic> _future;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/subscriptions/${widget.subscriptionId}/history');}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Subscription history')),
    body:FutureBuilder<dynamic>(
      future:_future,
      builder:(context,snapshot){
        if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return _empty(Icons.cloud_off,'Unable to load history',ApiClient.instance.errorMessage(snapshot.error!));
        final data=snapshot.data;
        final orders=data is Map&&data['orders'] is Map?(data['orders']['data'] as List? ?? []):[];
        if(orders.isEmpty)return _empty(Icons.history,'No delivery history','Completed subscription deliveries will appear here.');
        return ListView(
          children:orders.map<Widget>((order)=>ListTile(
            title:Text(order['order_number']?.toString()??'Order'),
            subtitle:Text(order['status']?.toString()??''),
          )).toList(),
        );
      },
    ),
  );
}

class PromotionsPage extends StatefulWidget {
  const PromotionsPage({super.key});
  @override State<PromotionsPage> createState()=>_PromotionsPageState();
}
class _PromotionsPageState extends State<PromotionsPage> {
  late Future<dynamic> _future;
  @override void initState(){super.initState();_future=ApiClient.instance.get('/promotions');}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Deals & promotions')),
    body:FutureBuilder<dynamic>(
      future:_future,
      builder:(context,snapshot){
        if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return _empty(Icons.cloud_off,'Unable to load promotions',ApiClient.instance.errorMessage(snapshot.error!));
        final rows=snapshot.data is List?snapshot.data as List:[];
        if(rows.isEmpty)return _empty(Icons.local_offer_outlined,'No active promotions','Check back for current Lando offers.');
        return ListView.builder(
          padding:const EdgeInsets.all(12),
          itemCount:rows.length,
          itemBuilder:(context,index){
            final promotion=rows[index] as Map;
            final type=promotion['type']?.toString()??'offer';
            final value=promotion['discount_value']?.toString()??'';
            final offer=type=='percentage'?'$value% off':type=='fixed_amount'?'KSh $value off':type;
            return Card(
              child:Padding(
                padding:const EdgeInsets.all(16),
                child:Column(
                  crossAxisAlignment:CrossAxisAlignment.start,
                  children:[
                    Text(promotion['name']?.toString()??'Special offer',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
                    if(promotion['description']!=null)Padding(padding:const EdgeInsets.only(top:5),child:Text(promotion['description'].toString())),
                    const SizedBox(height:10),
                    Row(
                      children:[
                        Container(
                          padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),
                          decoration:BoxDecoration(color:const Color(0xFFE7F4EB),borderRadius:BorderRadius.circular(8)),
                          child:Text(promotion['code']?.toString()??'',style:const TextStyle(color:_green,fontWeight:FontWeight.w900,letterSpacing:1)),
                        ),
                        const Spacer(),
                        Text(offer,style:const TextStyle(fontWeight:FontWeight.w800,color:_green)),
                      ],
                    ),
                    if(promotion['valid_until']!=null)Padding(padding:const EdgeInsets.only(top:8),child:Text('Valid until ${promotion['valid_until']}',style:const TextStyle(fontSize:11,color:Colors.black54))),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
  );
}

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override State<ForgotPasswordPage> createState()=>_ForgotPasswordPageState();
}
class _ForgotPasswordPageState extends State<ForgotPasswordPage>{
  final _email=TextEditingController();bool _busy=false;String? _message;bool _success=false;
  @override void dispose(){_email.dispose();super.dispose();}
  Future<void> _send()async{
    setState(()=>_busy=true);
    try{final result=await ApiClient.instance.post('/forgot-password',data:{'email':_email.text.trim()});setState((){_success=true;_message=result is Map?(result['message']?.toString()??'Reset instructions sent.'): 'Reset instructions sent.';});}
    catch(e){setState(()=>_message=ApiClient.instance.errorMessage(e));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Reset password')),body:ListView(padding:const EdgeInsets.all(22),children:[
    const Text('Enter the email address linked to your Lando account. We will send a password reset link.',style:TextStyle(fontSize:15)),
    const SizedBox(height:18),TextField(controller:_email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email address',border:OutlineInputBorder())),
    if(_message!=null)Padding(padding:const EdgeInsets.symmetric(vertical:14),child:Text(_message!,style:TextStyle(color:_success?_green:Colors.red))),
    FilledButton(onPressed:_busy?null:_send,child:_busy?const CircularProgressIndicator():const Text('Send reset link')),
  ]));
}
