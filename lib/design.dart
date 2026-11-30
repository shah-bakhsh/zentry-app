import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const ink = Color(0xff0f1b35), blue = Color(0xff2563eb), canvas = Color(0xfff6f8fc);
const border = Color(0xffe2e8f0);
ThemeData zentryTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(15));
  return ThemeData(useMaterial3:true, scaffoldBackgroundColor:canvas,
    colorScheme:ColorScheme.fromSeed(seedColor:blue).copyWith(primary:blue, surface:Colors.white),
    appBarTheme:const AppBarTheme(backgroundColor:Colors.white, foregroundColor:ink, surfaceTintColor:Colors.transparent,centerTitle:false),
    inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:Colors.white,
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(14)),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Color(0xff8190a4)))),
    filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(48,54),shape:shape)),
    outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(minimumSize:const Size(48,54),shape:shape)));
}

class WelcomePage extends StatelessWidget {
  final void Function(bool) onAccount;
  final VoidCallback onHelp;
  const WelcomePage({super.key, required this.onAccount, required this.onHelp});
  @override Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(toolbarHeight:68,title:const Text('zentry',style:TextStyle(fontWeight:FontWeight.bold)),
      actions:[TextButton(onPressed:onHelp,child:const Text('Help'))]),
    body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:484),
      child:ListView(padding:const EdgeInsets.fromLTRB(22,28,22,32),children:[
        Container(padding:const EdgeInsets.all(25),decoration:BoxDecoration(color:ink,borderRadius:BorderRadius.circular(25)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Expanded(child:Text('PRIVATE BY DESIGN',style:TextStyle(color:Color(0xff5eead4),fontSize:12))),
              SvgPicture.asset('assets/imgZeroKnowledgeShieldVector.svg',width:62,height:62)]),
            const Text('Your digital life,\nprotected by design.',style:TextStyle(color:Colors.white,fontSize:30,height:1.16,fontWeight:FontWeight.bold)),
            const SizedBox(height:16),const Text('Your vault is encrypted on your device. Only you can unlock it.',style:TextStyle(color:Colors.white,fontSize:15)),
            const SizedBox(height:48),const Text('ON-DEVICE ENCRYPTION  ·  PRIVATE BY DEFAULT',style:TextStyle(fontSize:11,color:Color(0xff9ff5e5)))
          ])),
        const SizedBox(height:36),FilledButton(onPressed:()=>onAccount(true),child:const Align(alignment:Alignment.centerLeft,child:Text('Create your account'))),
        const SizedBox(height:12),OutlinedButton(onPressed:()=>onAccount(false),child:const Align(alignment:Alignment.centerLeft,child:Text('I already have an account'))),
        const SizedBox(height:22),Card(color:Colors.white,child:ListTile(contentPadding:const EdgeInsets.all(16),
          title:const Text('Private by design',style:TextStyle(fontWeight:FontWeight.bold)),
          subtitle:const Text('Your master password never leaves your device.'),
          trailing:SvgPicture.asset('assets/imgIcon.svg',width:20,height:20))),
        const SizedBox(height:14),const Text('Early access · Use sample logins only.',textAlign:TextAlign.center)
      ])))));
}
