import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'vault.dart';

String generatePassword(int length) {
  const groups = ['ABCDEFGHJKLMNPQRSTUVWXYZ','abcdefghijkmnopqrstuvwxyz','23456789','!@#%&*?'];
  final random = Random.secure(), alphabet = groups.join();
  final chars = [for(final group in groups) group[random.nextInt(group.length)]];
  while(chars.length < length){chars.add(alphabet[random.nextInt(alphabet.length)]);}
  return (chars..shuffle(random)).join();
}

class Generator extends StatefulWidget {
  const Generator({super.key});
  @override State<Generator> createState()=>_GeneratorState();
}
class _GeneratorState extends State<Generator> {
  int length=24;
  late String value=generatePassword(length);
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Password generator')),body:ListView(padding:const EdgeInsets.all(22),children:[
    Card(child:Padding(padding:const EdgeInsets.all(20),child:SelectableText(value,style:Theme.of(context).textTheme.headlineSmall))),
    Text('Length: $length characters'),Slider(value:length.toDouble(),min:12,max:48,divisions:36,label:'$length',
      onChanged:(n)=>setState((){length=n.round();value=generatePassword(length);})),
    FilledButton(onPressed:()=>setState(()=>value=generatePassword(length)),child:const Text('Generate again')),
    TextButton(onPressed:()async{await Clipboard.setData(ClipboardData(text:value));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Password copied to clipboard')));},child:const Text('Copy password'))
  ]));
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Help center')),body:ListView(padding:const EdgeInsets.all(16),children:[
    for(final entry in const {
      'How do I start?':'Create an account with your email and a test password. Choose a separate vault master password and save the recovery key offline.',
      'Can I open my web vault?':'Sign in with the same Zentry account, then unlock with your master password or recovery key.',
      'How do I recover a locked vault?':'Select Use recovery key on the unlock screen. A reset of the account password cannot decrypt vault records.',
      'When does the vault lock?':'Leaving the app or five minutes of inactivity locks the vault.',
      'What can I store during early access?':'Use synthetic accounts and sample passwords while independent security review is pending.'
    }.entries) Card(child:ExpansionTile(title:Text(entry.key),children:[Padding(padding:const EdgeInsets.all(16),child:Text(entry.value))]))
  ]));
}

class SessionsPage extends StatefulWidget {
  final Api api;
  const SessionsPage({super.key,required this.api});
  @override State<SessionsPage> createState()=>_SessionsPageState();
}
class _SessionsPageState extends State<SessionsPage> {
  late Future<Json> sessions = widget.api.call('/v1/auth/sessions');
  bool busy=false;
  void refresh()=>setState(()=>sessions=widget.api.call('/v1/auth/sessions'));
  Future<void> revoke(Json session)async{
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Sign out this session?'),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Sign out'))]));
    if(yes!=true||!mounted)return;
    setState(()=>busy=true);
    try{await widget.api.call('/v1/auth/sessions/${session["id"]}',method:'DELETE');if(mounted)refresh();}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not revoke session. Please retry.')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Devices & sessions')),body:FutureBuilder<Json>(future:sessions,builder:(ctx,snap){
    if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
    if(!snap.hasData)return Center(child:TextButton(onPressed:refresh,child:const Text('Retry loading sessions')));
    return ListView(padding:const EdgeInsets.all(16),children:[for(final row in (snap.data!['sessions'] as List).cast<Json>())
      Card(child:ListTile(leading:const Icon(Icons.devices), title:Text(row['current']==true?'This session':'Other signed-in session'),
        subtitle:Text('Started ${DateTime.parse(row["created_at"]).toLocal().toString().split(".").first}'),
        trailing:row['current']==true?null:IconButton(tooltip:'Revoke session',onPressed:busy?null:()=>revoke(row),icon:const Icon(Icons.logout))))]);
  }));
}

class BackupPage extends StatefulWidget {
  final Api api; final bool restore;
  const BackupPage({super.key,required this.api,required this.restore});
  @override State<BackupPage> createState()=>_BackupPageState();
}
class _BackupPageState extends State<BackupPage> {
  final input=TextEditingController();bool busy=false;String? message;
  @override void dispose(){input.dispose();super.dispose();}
  Future<void> submit() async {
    setState(() {busy=true;message=null;});
    try{
      if(widget.restore){
        final parsed=jsonDecode(input.text) as Json;
        await widget.api.call('/v1/vault/import',method:'POST',body:parsed);
        if(mounted)Navigator.pop(context,true);
      }else{
        final data=await widget.api.call('/v1/vault/backup');
        if(!mounted)return;
        await Clipboard.setData(ClipboardData(text:jsonEncode(data)));
        if(mounted)setState(()=>message='Encrypted backup copied. Save it in a safe location.');
      }
    }catch(_){if(mounted)setState(()=>message='Unable to complete the backup operation. Check your connection and backup format.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.restore?'Restore backup':'Encrypted backup')),body:ListView(padding:const EdgeInsets.all(22),children:[
    Text(widget.restore?'Paste a Zentry encrypted backup to restore it into this empty vault. Keep the original master password or recovery key.':'Export your encrypted vault and wrapped keys. You will need your master password or recovery key to open the backup.'),
    if(widget.restore)TextField(controller:input,maxLines:6,decoration:const InputDecoration(labelText:'Encrypted backup JSON')),
    const SizedBox(height:18),FilledButton(onPressed:busy?null:submit,child:Text(widget.restore?'Restore vault':'Copy encrypted backup')),
    if(message!=null)Text(message!)
  ]));
}
