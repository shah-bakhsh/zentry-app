import 'package:flutter/material.dart';
import 'api.dart';

class AccountPassword extends StatefulWidget {
  final Api api;
  const AccountPassword({super.key, required this.api});
  @override State<AccountPassword> createState() => _AccountPasswordState();
}

class _AccountPasswordState extends State<AccountPassword> {
  final oldPassword = TextEditingController();
  final nextPassword = TextEditingController();
  final confirmation = TextEditingController();
  String? error;
  bool busy = false;
  @override void dispose() {
    oldPassword.dispose(); nextPassword.dispose(); confirmation.dispose();
    super.dispose();
  }
  Future<void> save() async {
    if (busy) return;
    if (nextPassword.text.length < 12 || nextPassword.text != confirmation.text ||
        nextPassword.text == oldPassword.text) {
      setState(() => error = 'Choose a different password of at least 12 characters and confirm it.'); return;
    }
    setState(() {busy=true; error=null;});
    try {
      await widget.api.call('/v1/auth/change-password',method:'POST',body:{
        'current_password':oldPassword.text, 'new_password':nextPassword.text});
      if(mounted) Navigator.pop(context,true);
    } on ApiError catch(e) {
      if(mounted)setState(()=>error=e.status==401?'Check the current account password.':e.message);
    } catch(_) {
      if(mounted)setState(()=>error='Could not connect. Try again.');
    } finally {if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Account password')),
    body:ListView(padding:const EdgeInsets.all(22),children:[
      const Text('Changing your account password signs out all sessions. Your vault still opens with its original master password.'),
      for(final field in {'Current password':oldPassword,'New password':nextPassword,'Confirm new password':confirmation}.entries)
        Padding(padding:const EdgeInsets.only(top:14),child:TextField(controller:field.value,obscureText:true,
          enableSuggestions:false,autocorrect:false,decoration:InputDecoration(labelText:field.key))),
      if(error!=null) Text(error!),const SizedBox(height:16),
      FilledButton(onPressed:busy?null:save,child:Text(busy?'Saving…':'Change password and sign out'))
    ]));
}
