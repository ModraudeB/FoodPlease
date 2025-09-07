import 'dart:convert';
import 'dart:io' show Platform, InternetAddress;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// Default to the ngrok public URL; we'll try to resolve it at startup and
// fall back to an appropriate local address depending on the platform.
String baseUrl = 'https://21e1452c44b3.ngrok-free.app';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // If running on Android emulator, prefer the host loopback immediately
  // (avoid relying on external ngrok DNS which may resolve but not route).
  if (!kIsWeb && Platform.isAndroid) {
    baseUrl = 'http://10.0.2.2:5000';
  } else {
    // try resolving the ngrok host; if it fails, pick a sensible local URL
    // depending on the platform where the app runs.
    try {
      final uri = Uri.parse(baseUrl);
      await InternetAddress.lookup(uri.host);
    } catch (e) {
      if (kIsWeb) {
        // When running Flutter Web locally, use localhost
        baseUrl = 'http://127.0.0.1:5000';
      } else {
        // iOS simulator / desktop
        baseUrl = 'http://127.0.0.1:5000';
      }
    }
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FoodPlease Demo',
      theme: ThemeData(primarySwatch: Colors.orange),
      home: const LoginPage(),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _userController =
      TextEditingController(text: 'admin');
  final TextEditingController _passController =
      TextEditingController(text: 'password');
  bool _loading = false;

  Future<void> _login() async {
    setState(() => _loading = true);
    final resp = await http.post(Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': _userController.text,
          'password': _passController.text
        }));
    setState(() => _loading = false);
    if (resp.statusCode == 200) {
      final token = jsonDecode(resp.body)['access_token'];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('access_token', token);
      if (!mounted) return;
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Login failed')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
                controller: _userController,
                decoration: const InputDecoration(labelText: 'Username')),
            TextField(
                controller: _passController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true),
            const SizedBox(height: 16),
            ElevatedButton(
                onPressed: _loading ? null : _login,
                child: _loading
                    ? const CircularProgressIndicator()
                    : const Text('Login')),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List items = [];
  bool loading = false;

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('access_token');
  }

  Future<void> load() async {
    setState(() => loading = true);
    final token = await _getToken();
    final resp = await http.get(Uri.parse('$baseUrl/comidas'),
        headers: {'Authorization': 'Bearer $token'});
    setState(() => loading = false);
    if (resp.statusCode == 200) {
      setState(() => items = jsonDecode(resp.body));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: ${resp.statusCode}')));
    }
  }

  Future<void> createItem() async {
    final token = await _getToken();
    final resp = await http.post(Uri.parse('$baseUrl/comidas'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token'
        },
        body: jsonEncode({'name': 'Nueva', 'price': 4.5}));
    if (resp.statusCode == 201) {
      load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Create failed: ${resp.statusCode}')));
    }
  }

  Future<void> deleteItem(int id) async {
    final token = await _getToken();
    final resp = await http.delete(Uri.parse('$baseUrl/comidas/$id'),
        headers: {'Authorization': 'Bearer $token'});
    if (resp.statusCode == 200) load();
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comidas'), actions: [
        IconButton(onPressed: load, icon: const Icon(Icons.refresh))
      ]),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final it = items[i];
                return ListTile(
                  title: Text(it['name'] ?? ''),
                  subtitle: Text('Precio: \$${it['price'] ?? 0}'),
                  trailing: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () => deleteItem(it['id'])),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
          onPressed: createItem, child: const Icon(Icons.add)),
    );
  }
}
