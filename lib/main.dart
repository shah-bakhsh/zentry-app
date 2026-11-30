import 'package:flutter/material.dart';
import 'package:cryptography/cryptography.dart';
import 'dart:async';
import 'api.dart';
import 'account_settings.dart';
import 'design.dart';
import 'tools.dart';
import 'vault.dart';

void main() => runApp(MaterialApp(
    title: 'Zentry',
    debugShowCheckedModeBanner: false,
    theme: zentryTheme(),
    home: const Welcome()));

class Welcome extends StatelessWidget {
  const Welcome({super.key});

  @override
  Widget build(BuildContext context) {
    void enter(bool register) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Workspace(startWithRegistration: register),
      ));
    }
    return WelcomePage(onAccount: enter, onHelp: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const HelpPage())));
  }
}

enum Screen { account, loadingVault, setup, locked, vault }

class Workspace extends StatefulWidget {
  final bool startWithRegistration;
  const Workspace({super.key, this.startWithRegistration = false});
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> with WidgetsBindingObserver {
  Api api = Api();
  Screen screen = Screen.account;
  final email = TextEditingController(), secret = TextEditingController();
  final search = TextEditingController();
  bool register = false, recovery = false, busy = false;
  String? message;
  Json meta = {};
  SecretKey? key;
  List<Json> items = [];
  int generation = 0, section = 0;
  bool emailAccounts = false;
  Future<void> checkEmailMode() async {
    try {
      final config = await api.call('/v1/auth/capabilities');
      if (mounted) setState(()=>emailAccounts = config['email_accounts'] == true);
    } catch (_) {
      // A capability lookup can be retried independently of account sign-in.
    }
  }
  Future<void> emailLink(String purpose, int epoch) async {
    if(!email.text.trim().contains('@')) throw const FormatException('Enter your email address first.');
    await api.call('/v1/auth/email/request',method:'POST',body:{'email':email.text.trim(),'purpose':purpose});
    if(mounted && epoch==generation) setState(()=>message='If eligible, you will receive an email. Open the link, then return here to sign in.');
  }
  Future<void> changePassword() async {
    final changed=await open<bool>(AccountPassword(api:api));
    if(mounted && changed==true) reset();
  }

  Timer? idle;

  @override
  void initState() {
    super.initState();
    register = widget.startWithRegistration;
    checkEmailMode();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    idle?.cancel();
    api.close();
    email.dispose();
    secret.dispose();
    search.dispose();
    super.dispose();
  }

  void touch() {
    idle?.cancel();
    if (screen == Screen.vault) idle = Timer(const Duration(minutes: 5), lock);
  }

  void lock() {
    generation++;
    idle?.cancel();
    key = null;
    items = [];
    search.clear(); section = 0;
    secret.clear();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route == ModalRoute.of(context));
      setState(() {
        busy = false;
        message = null;
        if (screen == Screen.vault) screen = Screen.locked;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      lock();
    }
  }

  Future<void> run(Future<void> Function(int) work) async {
    if (busy) return;
    final epoch = generation;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await work(epoch);
    } catch (e) {
      if (mounted && epoch == generation) {
        if (e is ApiError && e.status == 401 && screen != Screen.account)
          reset();
        setState(() => message = e is ApiError
            ? e.message
            : e is FormatException
                ? e.message
                : 'Could not finish. Check your connection, vault key and saved data.');
      }
    } finally {
      if (mounted && epoch == generation) setState(() => busy = false);
    }
  }

  void reset() {
    lock();
    api.close();
    api = Api();
    meta = {};
    recovery = false;
    setState(() => screen = Screen.account);
  }

  Future<void> loadMeta(int epoch) async {
    final result = await api.call('/v1/vault');
    if (!mounted || epoch != generation) return;
    meta = result;
    setState(() =>
        screen = meta['configured'] == true ? Screen.locked : Screen.setup);
  }

  Future<void> loadItems(SecretKey unlocked, int epoch) async {
    final response = await api.call('/v1/items');
    final decoded = <Json>[];
    for (final record in (response['items'] as List).cast<Json>()) {
      decoded.add({
        ...await decryptItem(unlocked, record),
        'id': record['id'],
        'revision': record['revision']
      });
    }
    if (!mounted || generation != epoch) return;
    key = unlocked;
    items = decoded;
    setState(() => screen = Screen.vault);
    touch();
  }

  Future<void> submit(int epoch) async {
    if(screen==Screen.account && register && emailAccounts) {
      await emailLink('signup',epoch); return;
    }
    final input = secret.text;
    if (screen == Screen.account && (!email.text.trim().contains('@') || input.isEmpty || (register && input.length < 12))) {
      throw const FormatException('Enter your email and an account password. New passwords need at least 12 characters.');
    }
    secret.clear();
    switch (screen) {
      case Screen.account:
        await api.call('/v1/auth/${register ? "register" : "login"}',
            method: 'POST',
            body: {'email': email.text.trim(), 'password': input});
        if (!mounted || epoch != generation) return;
        setState(() => screen = Screen.loadingVault);
        await loadMeta(epoch);
      case Screen.loadingVault:
        await loadMeta(epoch);
      case Screen.setup:
        final material = await createVault(input);
        if (!mounted || epoch != generation) return;
        final saved = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('Save your recovery key'),
                    content: SelectableText(material.recovery),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('I saved it offline'))
                    ]));
        if (saved != true || epoch != generation) return;
        await api.call('/v1/vault',
            method: 'POST',
            body: {'format_version': 1, 'envelopes': material.envelopes});
        if (!mounted || epoch != generation) return;
        await loadMeta(epoch);
      case Screen.locked:
        await loadItems(await unlock(meta, input, recovery), epoch);
      case Screen.vault:
        await loadItems(key!, epoch);
    }
  }

  Future<void> edit([Json? old]) async {
    final epoch = generation;
    final fields = await Navigator.push<Json>(
        context, MaterialPageRoute(builder: (_) => Editor(old: old)));
    if (fields == null || epoch != generation || key == null) return;
    await run((g) async {
      final cipher = await encryptItem(key!, fields);
      if (g != generation) return;
      await api.call(old == null ? '/v1/items' : '/v1/items/${old["id"]}',
          method: old == null ? 'POST' : 'PATCH',
          body: {...cipher, if (old != null) 'revision': old['revision']});
      if (g == generation) await loadItems(key!, g);
    });
  }

  Future<T?> open<T>(Widget child) => Navigator.of(context).push<T>(MaterialPageRoute<T>(builder:(_)=>child));
  Future<void> restoreBackup() async {
    final g=generation;
    final restored=await open<bool>(BackupPage(api:api,restore:true));
    if(restored==true && mounted && g==generation) await run(loadMeta);
  }

  Future<void> remove(Json item) async {
    final g = generation;
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) =>
            AlertDialog(title: const Text('Delete this login?'), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete'))
            ]));
    if (yes != true || g != generation) return;
    await run((epoch) async {
      await api.call('/v1/items/${item["id"]}?revision=${item["revision"]}',
          method: 'DELETE');
      if (epoch == generation) await loadItems(key!, epoch);
    });
  }

  @override
  Widget build(BuildContext context) {
    final inVault = screen == Screen.vault, account = screen == Screen.account;
    final title = switch (screen) {
      Screen.account => register ? 'Create an account' : 'Sign in',
      Screen.setup => 'Create your vault',
      Screen.locked => 'Unlock your vault',
      Screen.loadingVault => 'Load your vault',
      Screen.vault => ['Vault overview','Your vault','Security health','Settings & privacy'][section]
    };
    final shown = items.where((r) => ['title', 'website', 'username'].any((f) =>
        r[f].toString().toLowerCase().contains(search.text.toLowerCase())));
    return Listener(
        onPointerDown: (_) => touch(),
        child: Scaffold(
            bottomNavigationBar: inVault ? NavigationBar(selectedIndex:section, onDestinationSelected:(n)=>setState(()=>section=n),destinations:const [
              NavigationDestination(icon:Icon(Icons.home_outlined),label:'Home'),NavigationDestination(icon:Icon(Icons.key_outlined),label:'Vault'),
              NavigationDestination(icon:Icon(Icons.shield_outlined),label:'Security'),NavigationDestination(icon:Icon(Icons.tune),label:'Settings')]) : null,
            appBar: AppBar(title: const Text('zentry'), actions: [
              if(account) TextButton(onPressed:()=>open(const HelpPage()),child:const Text('Help')),
              if (inVault)
                IconButton(
                    tooltip: 'Lock vault',
                    onPressed: lock,
                    icon: const Icon(Icons.lock_outline)),
              if (!account)
                IconButton(
                    tooltip: 'Sign out',
                    onPressed: busy
                        ? null
                        : () => run((g) async {
                              await api.call('/v1/auth/logout', method: 'POST');
                              if (g == generation) reset();
                            }),
                    icon: const Icon(Icons.logout))
            ]),
            body: SafeArea(
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              Text(title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium),
                              const SizedBox(height: 8),
                              const Text(
                                  'Development build · Use test credentials only.'),
                              const SizedBox(height: 24),
                              if (account)
                                TextField(
                                    controller: email,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                        labelText: 'Email')),
                              if (!inVault && screen != Screen.loadingVault && !(account && register && emailAccounts))
                                TextField(
                                    controller: secret,
                                    obscureText: true,
                                    enableSuggestions: false,
                                    autocorrect: false,
                                    decoration: InputDecoration(
                                        labelText: account
                                            ? 'Account password'
                                            : recovery &&
                                                    screen == Screen.locked
                                                ? 'Recovery key'
                                                : 'Vault master password')),
                              if(account && !register && emailAccounts) TextButton(onPressed:busy?null:()=>run((g)=>emailLink("reset",g)),child:const Text("Forgot account password?")),
                              if (screen == Screen.setup)
                                const Text(
                                    'Choose a separate master password of at least 14 characters.'),
                              if (screen == Screen.locked)
                                TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => setState(() {
                                              recovery = !recovery;
                                              secret.clear();
                                            }),
                                    child: Text(recovery
                                        ? 'Use master password'
                                        : 'Use recovery key')),
                              if (message != null)
                                Text(message!,
                                    style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error)),
                              if (busy) const LinearProgressIndicator(),
                              if (!inVault)
                                FilledButton(
                                    onPressed: busy ? null : () => run(submit),
                                    child: Text(title)),
                              if (account)
                                TextButton(
                                    onPressed: busy
                                        ? null
                                        : () => setState(() {
                                              register = !register;
                                              secret.clear();
                                              message = null;
                                            }),
                                    child: Text(register
                                        ? 'Already registered? Sign in'
                                        : 'Create a test account')),
                              if(screen==Screen.setup) TextButton(onPressed: busy?null:restoreBackup,child:const Text('Restore encrypted backup')),
                              if(inVault && section==0)...[
                                Card(color:ink,child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                                  const Text('PRIVATE WORKSPACE',style:TextStyle(color:Color(0xff5eead4))),const SizedBox(height:12),
                                  Text('${items.length} saved logins',style:const TextStyle(color:Colors.white,fontSize:28,fontWeight:FontWeight.bold)),
                                  const Text('Vault unlocked on this device',style:TextStyle(color:Colors.white))
                                ]))),
                                FilledButton.icon(onPressed:()=>edit(),icon:const Icon(Icons.add),label:const Text('Add login')),
                                ListTile(leading:const Icon(Icons.key),title:const Text('Open vault'),onTap:()=>setState(()=>section=1)),
                                ListTile(leading:const Icon(Icons.password),title:const Text('Password generator'),onTap:()=>open(const Generator())),
                                ListTile(leading:const Icon(Icons.backup_outlined),title:const Text('Encrypted backup'),onTap:()=>open(BackupPage(api:api,restore:false))),
                              ],
                              if(inVault && section==2)...[
                                const Text('These checks run on this device.'),
                                for(final item in items.where((x)=>(x['password'] as String).length<12 || items.any((y)=>y['id']!=x['id'] && y['password']==x['password'])))
                                  Card(child:ListTile(leading:const Icon(Icons.key),title:Text(item['title']),subtitle:Text((item['password'] as String).length<12?'Short password':'Reused password'),onTap:()=>edit(item))),
                                if(!items.any((x)=>(x['password'] as String).length<12 || items.any((y)=>y['id']!=x['id'] && y['password']==x['password'])))
                                  Card(child:ListTile(title:Text(items.isEmpty?'Add a login to check its password':'No short or reused passwords found'))),
                              ],
                              if(inVault && section==3)...[
                                ListTile(title:const Text('Change account password'),onTap:changePassword),
                                ListTile(title:const Text('Devices & sessions'),onTap:()=>open(SessionsPage(api:api))),
                                ListTile(title:const Text('Recovery & backup'),onTap:()=>open(BackupPage(api:api,restore:false))),
                                ListTile(title:const Text('Help center'),onTap:()=>open(const HelpPage())),
                                ListTile(title:const Text('Lock vault'),onTap:lock)
                              ],
                              if (inVault && section==1) ...[
                                TextField(
                                    controller: search,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                        labelText: 'Search logins')),
                                Row(children: [
                                  FilledButton.icon(
                                      onPressed: busy ? null : () => edit(),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Add login')),
                                  IconButton(
                                      tooltip: 'Refresh',
                                      onPressed:
                                          busy ? null : () => run(submit),
                                      icon: const Icon(Icons.refresh))
                                ]),
                                if (shown.isEmpty)
                                  Text(items.isEmpty
                                      ? 'Your vault is empty.'
                                      : 'No matching logins.'),
                                for (final r in shown)
                                  ListTile(
                                      title: Text(r['title']),
                                      subtitle: Text(r['username']),
                                      onTap: busy ? null : () => edit(r),
                                      trailing: IconButton(
                                          tooltip: 'Delete login',
                                          onPressed:
                                              busy ? null : () => remove(r),
                                          icon:
                                              const Icon(Icons.delete_outline)))
                              ]
                            ]))))));
  }
}

class Editor extends StatefulWidget {
  final Json? old;
  const Editor({super.key, this.old});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final fields = {
    for (final name in ['title', 'website', 'username', 'password', 'notes'])
      name: TextEditingController(text: widget.old?[name] as String?)
  };
  bool visible = false;
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar:
          AppBar(title: Text(widget.old == null ? 'New login' : 'Edit login')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        for (final entry in fields.entries)
          TextField(
              controller: entry.value,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              obscureText: entry.key == 'password' && !visible,
              decoration: InputDecoration(
                  labelText: entry.key,
                  suffixIcon: entry.key == 'password'
                      ? IconButton(
                          tooltip: visible ? 'Hide password' : 'Show password',
                          icon: Icon(visible
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(() => visible = !visible))
                      : null)),
        TextButton.icon(icon:const Icon(Icons.password),label:const Text('Generate a password'),onPressed:()=>setState(()=>fields['password']!.text=generatePassword(24))),
        FilledButton(
            onPressed: fields['title']!.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, <String, dynamic>{
                      for (final e in fields.entries) e.key: e.value.text
                    }),
            child: const Text('Save login'))
      ]));
}
