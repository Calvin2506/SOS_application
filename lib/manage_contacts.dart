import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';

// A simple class to hold contact information
class Contact {
  final String name;
  final String number;

  Contact({required this.name, required this.number});

  // Factory constructor to create a Contact from a map (used when decoding JSON)
  factory Contact.fromJson(Map<String, dynamic> jsonData) {
    return Contact(
      name: jsonData['name'],
      number: jsonData['number'],
    );
  }

  // Method to convert a Contact object to a map (used when encoding to JSON)
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'number': number,
    };
  }
}

class ManageContactsScreen extends StatefulWidget {
  const ManageContactsScreen({super.key});

  @override
  State<ManageContactsScreen> createState() => _ManageContactsScreenState();
}

class _ManageContactsScreenState extends State<ManageContactsScreen> {
  List<Contact> _contacts = [];
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _numberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  // Load and decode contacts from JSON
  Future<void> _loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final String? contactsString = prefs.getString('emergency_contacts');
    if (contactsString != null) {
      final List<dynamic> contactsJson = jsonDecode(contactsString);
      setState(() {
        _contacts = contactsJson.map((json) => Contact.fromJson(json)).toList();
      });
    }
  }

  // Encode and save contacts as a JSON string
  Future<void> _saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final String contactsString = jsonEncode(_contacts.map((contact) => contact.toJson()).toList());
    await prefs.setString('emergency_contacts', contactsString);
  }

  Future<void> _addContact(Contact contact) async {
    setState(() => _contacts.add(contact));
    await _saveContacts();
  }

  Future<void> _removeContact(Contact contact) async {
    setState(() => _contacts.removeWhere((c) => c.name == contact.name && c.number == contact.number));
    await _saveContacts();
  }

  // Updated dialog with fields for both name and number
  void _showAddContactDialog() {
    _nameController.clear();
    _numberController.clear();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Add New Contact', style: GoogleFonts.poppins()),
          content: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: "Name", border: OutlineInputBorder()),
                  validator: (value) => value!.isEmpty ? 'Please enter a name' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _numberController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: "Phone Number", border: OutlineInputBorder()),
                  validator: (value) => value!.isEmpty ? 'Please enter a number' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (_formKey.currentState!.validate()) {
                  final newContact = Contact(name: _nameController.text, number: _numberController.text);
                  _addContact(newContact);
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Manage Contacts', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: _contacts.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 80,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
            ),
            const SizedBox(height: 20),
            Text(
                'No contacts added yet.',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                )
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(8.0),
        itemCount: _contacts.length,
        itemBuilder: (context, index) {
          final contact = _contacts[index];
          return Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              leading: Icon(Icons.person_pin_circle_rounded, color: Theme.of(context).colorScheme.primary),
              title: Text(contact.name, style: Theme.of(context).textTheme.titleMedium),
              subtitle: Text(contact.number, style: Theme.of(context).textTheme.bodyMedium),
              trailing: IconButton(
                icon: Icon(Icons.delete_forever_rounded, color: Theme.of(context).colorScheme.error),
                onPressed: () => _removeContact(contact),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddContactDialog,
        tooltip: 'Add Contact',
        child: const Icon(Icons.add),
      ),
    );
  }
}