// create_page.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CreatePage extends StatefulWidget {
  const CreatePage({super.key});
  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  final List<TextEditingController> _taskControllers = [TextEditingController()];
  bool _isLoading = false;

  void _addTaskField() {
    setState(() {
      _taskControllers.add(TextEditingController());
    });
  }

  Future<void> saveTasks() async {
    setState(() { _isLoading = true; });
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDocRef = FirebaseFirestore.instance.collection('users').doc(user.uid);

    try {
      List<Map<String, dynamic>> newTasks = [];
      for (var controller in _taskControllers) {
        if (controller.text.isNotEmpty) {
          newTasks.add({'taskName': controller.text.trim(), 'isDone': false});
        }
      }

      if (newTasks.isNotEmpty) {
        await userDocRef.set({'tasks': newTasks}, SetOptions(merge: true));

        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Tasks Set!'),
              content: const Text('Awesome! Your goals for the day are locked in. Keep going, we believe in you!'),
              actions: [ TextButton(onPressed: () => Navigator.pop(context), child: const Text('Let\'s Go!')) ],
            ),
          );
          setState(() {
            for (var c in _taskControllers) { c.clear(); }
            _taskControllers.removeRange(1, _taskControllers.length);
          });
        }
      }
    } catch (e) {
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to save tasks: $e'))); }
    }

    setState(() { _isLoading = false; });
  }

  @override
  void dispose() {
    for (var controller in _taskControllers) { controller.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Your List')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text('What are your goals for today?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: _taskControllers.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: TextField(controller: _taskControllers[index], decoration: InputDecoration(hintText: 'Task ${index + 1}', border: const OutlineInputBorder())),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text("Add Another Task"),
                onPressed: _addTaskField,
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : saveTasks,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigoAccent,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Accept & Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}