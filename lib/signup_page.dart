// signup_page.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SignupPage extends StatefulWidget {
  final VoidCallback showLoginPage;
  const SignupPage({super.key, required this.showLoginPage});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  Future<void> signUp() async {
    setState(() { _isLoading = true; });

    try {
      UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Create a user document with all necessary fields
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .set({
        'uid': userCredential.user!.uid,
        'email': _emailController.text.trim(),
        'displayName': '',
        'streak': 0,
        'highestStreak': 0, // NEW: Add highestStreak
        'badgesEarned': [],   // NEW: Add badgesEarned list
        'profile_pic_url': '',
        'lastCompletionDate': null,
        'completedDays': [],
      });
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Signup Failed'),
            content: Text(e.message ?? 'An unknown error occurred.'),
            actions: [ TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')) ],
          ),
        );
      }
    } finally {
      if (mounted) { setState(() { _isLoading = false; }); }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // UI is the same
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Create Account', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                const SizedBox(height: 50),
                TextField(controller: _emailController, decoration: const InputDecoration(hintText: 'Email', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(hintText: 'Password', border: OutlineInputBorder())),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _isLoading ? null : signUp,
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Sign Up'),
                ),
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: widget.showLoginPage,
                  child: const Text('Already a member? Log in', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}