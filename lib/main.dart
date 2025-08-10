import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telephony/telephony.dart';
import 'package:google_fonts/google_fonts.dart';
import 'manage_contacts.dart'; // Imports the Contact class

void main() {
  runApp(const CardiacEmergencyApp());
}

class CardiacEmergencyApp extends StatelessWidget {
  const CardiacEmergencyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cardiac SOS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2A3C5B),
          brightness: Brightness.dark,
        ),
        textTheme: GoogleFonts.poppinsTextTheme(
          ThemeData(brightness: Brightness.dark).textTheme,
        ),
      ),
      home: const SOSScreen(),
    );
  }
}

class SOSScreen extends StatefulWidget {
  const SOSScreen({super.key});

  @override
  State<SOSScreen> createState() => _SOSScreenState();
}

class _SOSScreenState extends State<SOSScreen> with SingleTickerProviderStateMixin {
  final Telephony _telephony = Telephony.instance;
  bool _isSending = false;
  String _statusMessage = 'Press the button in an emergency.';

  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animationController, curve: Curves.easeInOut)
    );
    _animationController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _triggerSOS() async {
    setState(() => _isSending = true);
    final prefs = await SharedPreferences.getInstance();
    final String? contactsString = prefs.getString('emergency_contacts');
    List<Contact> contacts = [];

    if (contactsString != null) {
      final List<dynamic> contactsJson = jsonDecode(contactsString);
      contacts = contactsJson.map((json) => Contact.fromJson(json)).toList();
    }

    if (contacts.isEmpty) {
      _updateStatus('No contacts. Please add one first.', isError: true);
      setState(() => _isSending = false);
      return;
    }

    final Contact? selectedContact = await _showContactSelectionDialog(contacts);

    if (selectedContact != null) {
      await _sendAlert(selectedContact);
    } else {
      _updateStatus('SOS cancelled.');
    }
    if(mounted) setState(() => _isSending = false);
  }

  Future<Contact?> _showContactSelectionDialog(List<Contact> contacts) async {
    return showDialog<Contact>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose Emergency Contact'),
        content: SizedBox(
          width: double.minPositive,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: contacts.length,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text(contacts[index].name),
                subtitle: Text(contacts[index].number),
                onTap: () => Navigator.of(context).pop(contacts[index]),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))],
      ),
    );
  }

  Future<void> _sendAlert(Contact contact) async {
    _updateStatus('Requesting permissions...');
    bool permissionsGranted = await _requestPermissions();
    if (!permissionsGranted) { _updateStatus('Permissions denied.', isError: true); return; }

    _updateStatus('Getting your location...');
    Position? position = await _getCurrentLocation();
    String message = _createEmergencyMessage(position);

    _updateStatus('Sending emergency SMS to ${contact.name}...');
    await _sendSms(message, contact.number);

    _updateStatus('Calling ${contact.name}...');
    await _makeCall(contact.number);
  }

  void _updateStatus(String message, {bool isError = false}) {
    if (mounted) {
      setState(() {
        _statusMessage = message;
        _isSending = isError ? false : _isSending;
      });
    }
  }

  Future<bool> _requestPermissions() async {
    Map<Permission, PermissionStatus> statuses = await [Permission.sms, Permission.location, Permission.phone].request();
    return statuses[Permission.sms]!.isGranted && statuses[Permission.location]!.isGranted && statuses[Permission.phone]!.isGranted;
  }

  Future<Position?> _getCurrentLocation() async {try {return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);} catch (e) {return null;}}

  String _createEmergencyMessage(Position? pos) => "EMERGENCY! I need immediate medical help (possible heart attack).\n${pos != null ? 'My current location: http://maps.google.com/maps?q=${pos.latitude},${pos.longitude}' : 'Location not available.'}";

  Future<bool> _sendSms(String msg, String num) async {try {await _telephony.sendSms(to: num, message: msg, isMultipart: true); return true;} catch (e) {return false;}}

  Future<void> _makeCall(String num) async {try {await _telephony.dialPhoneNumber(num);} catch (e) {_updateStatus('Failed to make call.', isError: true);}}

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final buttonSize = size.width * 0.6;

    return Scaffold(
      appBar: AppBar(
        title: Text('Emergency SOS', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.manage_accounts_rounded),
            tooltip: 'Manage Contacts',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ManageContactsScreen())),
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 1.0,
            colors: [
              Theme.of(context).colorScheme.primary.withOpacity(0.1),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[
                Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
                SizedBox(
                  width: buttonSize,
                  height: buttonSize,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      FadeTransition(
                        opacity: _animation,
                        child: ScaleTransition(
                          scale: _animation,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.red.withOpacity(0.4),
                            ),
                          ),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: _isSending ? null : _triggerSOS,
                        style: ElevatedButton.styleFrom(
                          shape: const CircleBorder(),
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          elevation: 10,
                        ),
                        child: _isSending
                            ? const CircularProgressIndicator(color: Colors.white)
                            : Text(
                          'SOS',
                          style: GoogleFonts.poppins(
                            fontSize: buttonSize * 0.3,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Press SOS to choose a contact and send an alert. Manage contacts using the icon above.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}