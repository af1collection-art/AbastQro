import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const AbastQro());
}
class AbastQro extends StatelessWidget {
  const AbastQro({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'AbastQro', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff173B57)), useMaterial3: true),
    home: StreamBuilder<User?>(stream: FirebaseAuth.instance.authStateChanges(), builder: (context,s) {
      if(s.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child:CircularProgressIndicator()));
      return s.data == null ? const Login() : const Catalogo();
    }));
}
class Login extends StatefulWidget {
  const Login({super.key});
  @override State<Login> createState()=>_LoginState();
}
class _LoginState extends State<Login> {
  final email=TextEditingController(), password=TextEditingController();
  bool busy=false;
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  Future<void> login() async {
    setState(()=>busy=true);
    try {await FirebaseAuth.instance.signInWithEmailAndPassword(email:email.text.trim(),password:password.text);}
    catch (_) {if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No fue posible iniciar sesión. Revisa tus datos y conexión.')));}
    finally {if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(body:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(children:[
    const Icon(Icons.shopping_cart,size:64,color:Color(0xffD6AA50)),const Text('AbastQro',style:TextStyle(fontSize:32,fontWeight:FontWeight.bold,color:Color(0xff173B57))),const Text('Surtimos tu negocio, impulsamos el Bajío.'),
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Correo electrónico')),
    TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Contraseña')),
    const SizedBox(height:20),FilledButton(onPressed:busy?null:login,child:Text(busy?'Conectando…':'Iniciar sesión'))]))));
}
class Catalogo extends StatelessWidget {
  const Catalogo({super.key});
  CollectionReference<Map<String,dynamic>> get productos=>FirebaseFirestore.instance.collection('productos');
  void aviso(BuildContext c,String m){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(m)));}
  Future<void> editar(BuildContext context,[DocumentSnapshot<Map<String,dynamic>>? doc]) async {
    final data=doc?.data()??{};
    final keys=['codigo','nombre','marca','categoria','precio','proveedor','unidades','presentacion'];
    final controllers={for(final k in keys) k:TextEditingController(text:data[k]?.toString()??'')};
    final form=GlobalKey<FormState>();
    final result=await showDialog<Map<String,dynamic>>(context:context,builder:(c)=>AlertDialog(title:Text(doc==null?'Agregar producto':'Actualizar producto'),content:SingleChildScrollView(child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[for(final k in keys) TextFormField(controller:controllers[k],decoration:InputDecoration(labelText:k),keyboardType:k=='precio'||k=='unidades'?const TextInputType.numberWithOptions(decimal:true):TextInputType.text,validator:(v){final t=v?.trim()??'';if(t.isEmpty||t.length>150)return 'Campo requerido (máximo 150 caracteres)';if(k=='precio'){final n=double.tryParse(t);if(n==null||!n.isFinite||n<0)return 'Precio inválido';}if(k=='unidades'&&(int.tryParse(t)==null||int.parse(t)<0))return 'Unidades inválidas';return null;})]))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancelar')),FilledButton(onPressed:(){if(form.currentState!.validate()){Navigator.pop(c,{for(final k in keys) k:k=='precio'?double.parse(controllers[k]!.text.trim()):k=='unidades'?int.parse(controllers[k]!.text.trim()):controllers[k]!.text.trim(),'actualizado':FieldValue.serverTimestamp()});}},child:const Text('Guardar'))]));
    for(final controller in controllers.values){controller.dispose();}
    if(result==null)return;
    try {if(doc==null){await productos.add(result);}else{await doc.reference.update(result);}aviso(context,'Producto guardado');}catch(_){aviso(context,'No se pudo guardar. Verifica permisos y conexión.');}
  }
  Future<void> borrar(BuildContext context,DocumentSnapshot<Map<String,dynamic>> doc) async {
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Eliminar producto'),content:Text('¿Eliminar ${doc.data()?['nombre']}?'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Eliminar'))]));
    if(ok!=true)return;
    try{await doc.reference.delete();aviso(context,'Producto eliminado');}catch(_){aviso(context,'No se pudo eliminar.');}
  }
  @override Widget build(BuildContext context){final uid=FirebaseAuth.instance.currentUser!.uid;return StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:FirebaseFirestore.instance.collection('usuarios').doc(uid).snapshots(),builder:(context,role){final admin=role.data?.data()?['rol']=='admin';return Scaffold(appBar:AppBar(backgroundColor:const Color(0xff173B57),foregroundColor:Colors.white,title:const Text('AbastQro | Catálogo'),actions:[IconButton(tooltip:'Cerrar sesión',onPressed:()=>FirebaseAuth.instance.signOut(),icon:const Icon(Icons.logout))]),floatingActionButton:admin?FloatingActionButton(onPressed:()=>editar(context),child:const Icon(Icons.add)):null,body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:productos.orderBy('nombre').snapshots(),builder:(context,s){if(s.hasError)return const Center(child:Text('No se pudo consultar el catálogo.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());final docs=s.data!.docs;if(docs.isEmpty)return const Center(child:Text('No hay productos registrados.'));return ListView.builder(itemCount:docs.length,itemBuilder:(context,i){final d=docs[i],p=d.data();return Card(child:ListTile(leading:const Icon(Icons.inventory_2),title:Text('${p['nombre']}'),subtitle:Text('${p['codigo']} • ${p['presentacion']}\nMXN ${p['precio']} | Existencias: ${p['unidades']}'),isThreeLine:true,trailing:admin?Row(mainAxisSize:MainAxisSize.min,children:[IconButton(tooltip:'Editar',onPressed:()=>editar(context,d),icon:const Icon(Icons.edit)),IconButton(tooltip:'Eliminar',onPressed:()=>borrar(context,d),icon:const Icon(Icons.delete_outline))]):null));});}));});}
}
