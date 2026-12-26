import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

const String apiBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

void main() => runApp(const HChatApp());

class HChatApp extends StatelessWidget {
  const HChatApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'H-Chat',
    theme: ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xfff5f6fa),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff3978f6)),
      useMaterial3: true,
      fontFamily: 'Roboto',
    ),
    home: const SessionGate(),
  );
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}
class _SessionGateState extends State<SessionGate> {
  String? token;
  String? userName;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() { token = p.getString('token'); userName = p.getString('name'); });
    });
  }
  @override
  Widget build(BuildContext context) {
    if (token == null && userName == null) return const AuthPage();
    if (token == null) return const AuthPage();
    return HomePage(token: token!, name: userName ?? 'مستخدم');
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});
  @override
  State<AuthPage> createState() => _AuthPageState();
}
class _AuthPageState extends State<AuthPage> {
  final email = TextEditingController(), password = TextEditingController(), name = TextEditingController();
  bool register = false, busy = false;
  String error = '';
  Future<void> submit() async {
    setState(() { busy = true; error = ''; });
    try {
      final response = await http.post(Uri.parse('$apiBaseUrl/auth/${register ? 'register' : 'login'}'),
        headers: {'Content-Type':'application/json'},
        body: jsonEncode({'email':email.text.trim(),'password':password.text,'name':name.text.trim()}));
      final data = jsonDecode(response.body);
      if (response.statusCode >= 400) throw Exception(data['error'] ?? 'تعذر تسجيل الدخول');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', data['token']);
      await prefs.setString('name', data['user']['name']);
      if (!mounted) return;
      Navigator.pushReplacement(context, CupertinoPageRoute(builder: (_) => HomePage(token:data['token'], name:data['user']['name'])));
    } catch (e) { setState(() => error = e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(26), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height:35),
        const CircleAvatar(radius:42, backgroundColor: Color(0xff3978f6), child: Icon(CupertinoIcons.chat_bubble_2_fill, color:Colors.white, size:38)),
        const SizedBox(height:18),
        const Text('H-Chat', textAlign:TextAlign.center, style:TextStyle(fontSize:34,fontWeight:FontWeight.w800)),
        const Text('مراسلاتك، بطريقة أبسط', textAlign:TextAlign.center, style:TextStyle(color:Colors.black54)),
        const SizedBox(height:35),
        if (register) _field(name, 'الاسم', CupertinoIcons.person),
        _field(email, 'البريد الإلكتروني', CupertinoIcons.mail),
        _field(password, 'كلمة المرور', CupertinoIcons.lock, obscure:true),
        if (error.isNotEmpty) Padding(padding:const EdgeInsets.only(top:10), child:Text(error,style:const TextStyle(color:Colors.red))),
        const SizedBox(height:18),
        FilledButton(
          onPressed: busy ? null : submit,
          style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:16), shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16))),
          child:busy ? const CircularProgressIndicator(color:Colors.white) : Text(register ? 'إنشاء حساب' : 'تسجيل الدخول')),
        TextButton(onPressed:()=>setState(()=>register=!register), child:Text(register?'لديك حساب؟ تسجيل الدخول':'إنشاء حساب جديد')),
      ],
    )))),
  );
  Widget _field(TextEditingController c,String hint,IconData icon,{bool obscure=false}) => Padding(
    padding:const EdgeInsets.only(bottom:12), child:TextField(controller:c, obscureText:obscure,
      decoration:InputDecoration(prefixIcon:Icon(icon),hintText:hint,filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))));
}

class HomePage extends StatefulWidget {
  final String token, name;
  const HomePage({super.key,required this.token,required this.name});
  @override
  State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage> {
  List<dynamic> users=[];
  bool loading=true;
  String error='';
  @override
  void initState(){super.initState();loadUsers();}
  Future<void> loadUsers() async {
    try {
      final r=await http.get(Uri.parse('$apiBaseUrl/users'),headers:{'Authorization':'Bearer ${widget.token}'});
      if(r.statusCode>=400) throw Exception('تعذر تحميل المستخدمين');
      setState(()=>users=jsonDecode(r.body)['users']);
    } catch(e){setState(()=>error=e.toString());}
    finally{setState(()=>loading=false);}
  }
  Future<void> logout() async {
    final p=await SharedPreferences.getInstance(); await p.remove('token'); await p.remove('name');
    if(mounted) Navigator.pushAndRemoveUntil(context,CupertinoPageRoute(builder:(_)=>const AuthPage()),(_)=>false);
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('H-Chat',style:TextStyle(fontWeight:FontWeight.bold)),actions:[IconButton(onPressed:loadUsers,icon:const Icon(CupertinoIcons.refresh)),IconButton(onPressed:logout,icon:const Icon(CupertinoIcons.square_arrow_right))]),
    body:RefreshIndicator(onRefresh:loadUsers,child:loading?const Center(child:CircularProgressIndicator()):error.isNotEmpty?ListView(children:[Padding(padding:const EdgeInsets.all(24),child:Text('$error\nتأكد من تشغيل الخادم وعنوانه.'))]):users.isEmpty?const Center(child:Text('لا يوجد مستخدمون بعد')):ListView.separated(
      itemCount:users.length,separatorBuilder:(_,__)=>const Divider(height:1,indent:78),
      itemBuilder:(context,i){final u=users[i];return ListTile(
        contentPadding:const EdgeInsets.symmetric(horizontal:18,vertical:6),
        leading:CircleAvatar(backgroundColor:const Color(0xffe4edff),child:Text((u['name']??'?').toString().characters.first.toUpperCase(),style:const TextStyle(color:Color(0xff3978f6),fontWeight:FontWeight.bold))),
        title:Text(u['name']??'مستخدم',style:const TextStyle(fontWeight:FontWeight.w600)),
        subtitle:const Text('ابدأ محادثة جديدة'),
        trailing:const Icon(CupertinoIcons.chevron_forward,size:17),
        onTap:()=>Navigator.push(context,CupertinoPageRoute(builder:(_)=>ChatPage(token:widget.token,peerId:u['id'].toString(),peerName:u['name'].toString()))),
      );},
    )),
  );
}

class ChatPage extends StatefulWidget {
  final String token,peerId,peerName;
  const ChatPage({super.key,required this.token,required this.peerId,required this.peerName});
  @override
  State<ChatPage> createState()=>_ChatPageState();
}
class _ChatPageState extends State<ChatPage>{
  final input=TextEditingController();
  final scroll=ScrollController();
  final List<Map<String,dynamic>> messages=[];
  io.Socket? socket;
  String? myId;
  bool ready=false;
  String error='';
  @override
  void initState(){super.initState();connect();}
  Future<void> connect() async {
    try {
      final me=await http.get(Uri.parse('$apiBaseUrl/me'),headers:{'Authorization':'Bearer ${widget.token}'});
      if(me.statusCode>=400) throw Exception('انتهت الجلسة، سجل الدخول مجدداً');
      myId=jsonDecode(me.body)['user']['id'].toString();
      final history=await http.get(Uri.parse('$apiBaseUrl/messages/${widget.peerId}'),headers:{'Authorization':'Bearer ${widget.token}'});
      if(history.statusCode<400){messages.addAll(List<Map<String,dynamic>>.from(jsonDecode(history.body)['messages']));}
      socket=io.io(apiBaseUrl,io.OptionBuilder().setTransports(['websocket']).setAuth({'token':widget.token}).disableAutoConnect().build());
      socket!.onConnect((_)=>socket!.emit('join',{'peerId':widget.peerId}));
      socket!.on('message',(data){if(!mounted)return;setState(()=>messages.add(Map<String,dynamic>.from(data)));});
      socket!.connect();
      setState(()=>ready=true);
    }catch(e){setState(()=>error=e.toString());}
  }
  Future<void> send() async {
    final text=input.text.trim(); if(text.isEmpty)return; input.clear();
    try {
      final r=await http.post(Uri.parse('$apiBaseUrl/messages'),headers:{'Authorization':'Bearer ${widget.token}','Content-Type':'application/json'},body:jsonEncode({'to':widget.peerId,'text':text}));
      if(r.statusCode>=400) throw Exception(jsonDecode(r.body)['error']??'تعذر الإرسال');
      final m=Map<String,dynamic>.from(jsonDecode(r.body)['message']);
      if(mounted)setState(()=>messages.add(m));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  }
  @override
  void dispose(){socket?.dispose();input.dispose();scroll.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Row(children:[CircleAvatar(radius:17,child:Text(widget.peerName.characters.first)),const SizedBox(width:10),Expanded(child:Text(widget.peerName))])),
    body:Column(children:[
      if(error.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(error,style:const TextStyle(color:Colors.red))),
      Expanded(child:ListView.builder(controller:scroll,padding:const EdgeInsets.all(16),itemCount:messages.length,itemBuilder:(c,i){
        final m=messages[i],mine=m['sender_id'].toString()==myId;
        return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
          constraints:BoxConstraints(maxWidth:MediaQuery.of(context).size.width*.78),
          margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.symmetric(horizontal:15,vertical:11),
          decoration:BoxDecoration(color:mine?const Color(0xff3978f6):Colors.white,borderRadius:BorderRadius.circular(19)),
          child:Text(m['text']??'',style:TextStyle(color:mine?Colors.white:Colors.black87,fontSize:16)),
        ));
      })),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(children:[
        Expanded(child:TextField(controller:input,onSubmitted:(_)=>send(),decoration:InputDecoration(hintText:'اكتب رسالة...',filled:true,fillColor:Colors.white,contentPadding:const EdgeInsets.symmetric(horizontal:17,vertical:12),border:OutlineInputBorder(borderRadius:BorderRadius.circular(25),borderSide:BorderSide.none)))),
        const SizedBox(width:8),CircleAvatar(backgroundColor:const Color(0xff3978f6),child:IconButton(onPressed:ready?send:null,icon:const Icon(CupertinoIcons.arrow_up,color:Colors.white))),
      ]))),
    ]),
  );
}
