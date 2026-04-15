import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:telephony_fix/telephony.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const LimbuzzApp());
}

class LimbuzzApp extends StatelessWidget {
  const LimbuzzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Limbuzz SOS',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.red),
        useMaterial3: true,
      ),
      home: const DashboardPage(),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final Telephony telephony = Telephony.instance;
  List<String> userEmergencyContacts = [];

  @override
  void initState() {
    super.initState();
    _loadContacts(); // Load saved numbers as soon as app opens
  }

  // Fetch contacts from local phone memory
  _loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      userEmergencyContacts = prefs.getStringList('emergency_numbers') ?? [];
    });
  }

  Future<Position> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return Future.error('Location services are disabled.');

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied)
        return Future.error('Denied');
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }

  void _triggerMultiContactSOS() async {
    // Reload contacts right before SOS to be sure we have the latest
    final prefs = await SharedPreferences.getInstance();
    userEmergencyContacts = prefs.getStringList('emergency_numbers') ?? [];

    if (userEmergencyContacts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("No contacts saved! Tap 'My Contacts' to add some.")),
      );
      return;
    }

    try {
      bool? permissionsGranted = await telephony.requestPhoneAndSmsPermissions;

      if (permissionsGranted == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Alerting contacts and starting SOS call...")),
        );

        Position position = await _determinePosition();
        String mapUrl =
            "https://www.google.com/maps?q=${position.latitude},${position.longitude}";
        String message = "EMERGENCY! I need help. My live location: $mapUrl";

        for (String contact in userEmergencyContacts) {
          await telephony.sendSms(to: contact, message: message);
        }

        if (userEmergencyContacts.isNotEmpty) {
          await FlutterPhoneDirectCaller.callNumber(userEmergencyContacts[0]);
        }
      }
    } catch (e) {
      debugPrint("SOS Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text("Limbuzz",
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Emergency Personnel",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text("Tap a category to find nearby assistance units.",
                style: TextStyle(color: Colors.black54)),
            const SizedBox(height: 25),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                children: [
                  _buildPersonnelCard(
                      "Hospitals", Icons.local_hospital, Colors.red, () {}),
                  _buildPersonnelCard(
                      "Fire Service", Icons.fire_truck, Colors.orange, () {}),
                  _buildPersonnelCard(
                      "Police", Icons.local_police, Colors.blue, () {}),
                  _buildPersonnelCard("My Contacts", Icons.people, Colors.green,
                      () async {
                    // Navigate to the settings page and refresh list when coming back
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const ContactSettingsPage()),
                    );
                    _loadContacts();
                  }),
                ],
              ),
            ),
            GestureDetector(
              onTap: _triggerMultiContactSOS,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black26,
                        blurRadius: 12,
                        offset: Offset(0, 6))
                  ],
                ),
                child: const Center(
                  child: Text("TRIGGER INSTANT SOS",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1)),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildPersonnelCard(
      String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
                color: Colors.black12, blurRadius: 8, offset: Offset(0, 4))
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, size: 35, color: color),
            ),
            const SizedBox(height: 12),
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

// --- THIS IS THE NEW INPUT SCREEN ---
class ContactSettingsPage extends StatefulWidget {
  const ContactSettingsPage({super.key});

  @override
  State<ContactSettingsPage> createState() => _ContactSettingsPageState();
}

class _ContactSettingsPageState extends State<ContactSettingsPage> {
  final TextEditingController _controller = TextEditingController();
  List<String> _contacts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _contacts = prefs.getStringList('emergency_numbers') ?? []);
  }

  _add() async {
    if (_controller.text.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      _contacts.add(_controller.text.trim());
      await prefs.setStringList('emergency_numbers', _contacts);
      _controller.clear();
      setState(() {});
    }
  }

  _remove(int index) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _contacts.removeAt(index));
    await prefs.setStringList('emergency_numbers', _contacts);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Setup SOS Contacts")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Expanded(
                    child: TextField(
                        controller: _controller,
                        decoration: const InputDecoration(
                            hintText: "Enter Phone Number"),
                        keyboardType: TextInputType.phone)),
                IconButton(
                    icon: const Icon(Icons.add_circle,
                        color: Colors.green, size: 35),
                    onPressed: _add),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _contacts.length,
              itemBuilder: (context, index) => ListTile(
                title: Text(_contacts[index]),
                trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _remove(index)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
