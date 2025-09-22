// profile_page.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final user = FirebaseAuth.instance.currentUser!;
  DateTime _focusedDay = DateTime.now();
  bool _isUploading = false;
  final _displayNameController = TextEditingController();

  Future<void> _changeProfilePicture() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (image == null) return;

    File imageFile = File(image.path);

    try {
      final storageRef = FirebaseStorage.instance.ref().child('profile_pictures').child(user.uid);
      await storageRef.putFile(imageFile);
      final String downloadUrl = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'profile_pic_url': downloadUrl
      });
    } catch (e) {
      if(mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update profile picture: $e'))); }
    }
  }

  Future<void> _onTasksCompleted(Map<String, dynamic> currentUserData) async {
    setState(() { _isUploading = true; });

    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (image == null) {
      setState(() { _isUploading = false; });
      return;
    }
    File imageFile = File(image.path);

    try {
      final storageRef = FirebaseStorage.instance.ref().child('post_images').child('${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await storageRef.putFile(imageFile);
      final String downloadUrl = await storageRef.getDownloadURL();

      final userDocRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final today = DateTime.utc(DateTime.now().year, DateTime.now().month, DateTime.now().day);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(userDocRef);
        if (!snapshot.exists) { throw Exception("User does not exist!"); }

        var userData = snapshot.data()! as Map<String, dynamic>;
        int currentStreak = userData['streak'] ?? 0;
        int highestStreak = userData['highestStreak'] ?? 0;
        String displayName = currentUserData['displayName'] ?? user.email!;
        String profilePicUrl = currentUserData['profile_pic_url'] ?? '';
        Timestamp? lastCompletionTimestamp = userData['lastCompletionDate'];
        DateTime? lastCompletionDate;
        if (lastCompletionTimestamp != null) { lastCompletionDate = lastCompletionTimestamp.toDate(); }

        int newStreak = currentStreak;
        List<String> newBadges = List<String>.from(userData['badgesEarned'] ?? []);

        if (lastCompletionDate == null || today.isAfter(lastCompletionDate)) {
          if (lastCompletionDate != null && today.difference(lastCompletionDate).inDays == 1) {
            newStreak++;
          } else {
            newStreak = 1;
          }

          if (newStreak > highestStreak) {
            highestStreak = newStreak;
          }
          if (newStreak >= 10 && !newBadges.contains('10-day-streak')) {
            newBadges.add('10-day-streak');
          }

          transaction.update(userDocRef, {
            'streak': newStreak,
            'highestStreak': highestStreak,
            'badgesEarned': newBadges,
            'lastCompletionDate': Timestamp.fromDate(today),
            'completedDays': FieldValue.arrayUnion([Timestamp.fromDate(today)])
          });

          final newPostRef = FirebaseFirestore.instance.collection('posts').doc();
          transaction.set(newPostRef, {
            'imageUrl': downloadUrl,
            'userId': user.uid,
            'userEmail': user.email,
            'displayName': displayName,
            'userProfilePicUrl': profilePicUrl,
            'streak': newStreak,
            'timestamp': FieldValue.serverTimestamp(),
            'likes': [],
          });
        }
      });
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post uploaded successfully!'))); }
    } catch (e) {
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to upload: $e'))); }
    } finally {
      if (mounted) { setState(() { _isUploading = false; }); }
    }
  }

  Future<void> _saveDisplayName() async {
    if (_displayNameController.text.isNotEmpty) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'displayName': _displayNameController.text.trim()
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Display name updated!')));
      }
    }
  }

  Future<void> _updateTaskStatus(List<dynamic> tasks, int index, bool isDone) async {
    List<dynamic> newTasks = List.from(tasks);
    newTasks[index]['isDone'] = isDone;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({'tasks': newTasks});
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [ IconButton(icon: const Icon(Icons.logout), onPressed: () => FirebaseAuth.instance.signOut()) ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting || !snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: CircularProgressIndicator());
          }
          var userData = snapshot.data!.data() as Map<String, dynamic>;

          String displayName = userData['displayName'] ?? '';
          if (displayName.isEmpty) { displayName = user.email!; }

          if (_displayNameController.text.isEmpty) {
            _displayNameController.text = userData['displayName'] ?? '';
          }

          String profilePicUrl = userData['profile_pic_url'] ?? '';
          List<dynamic> tasks = userData['tasks'] ?? [];
          List<DateTime> completedDays = (userData['completedDays'] as List<dynamic>? ?? []).map((ts) => (ts as Timestamp).toDate()).toList();
          List<String> badges = List<String>.from(userData['badgesEarned'] ?? []);
          bool allTasksCompleted = tasks.isNotEmpty && tasks.every((task) => task['isDone'] == true);

          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              Center(
                child: GestureDetector(
                  onTap: _changeProfilePicture,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.indigo,
                    backgroundImage: profilePicUrl.isNotEmpty ? NetworkImage(profilePicUrl) : null,
                    child: profilePicUrl.isEmpty ? const Icon(Icons.person, size: 50, color: Colors.white) : null,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(child: Text(displayName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
              const SizedBox(height: 20),
              TextFormField(
                controller: _displayNameController,
                decoration: InputDecoration(
                    labelText: 'Edit Display Name',
                    hintText: 'Your public name',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.save, size: 20),
                      onPressed: _saveDisplayName,
                    )
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column( children: [
                      const Text('Streak', style: TextStyle(color: Colors.white70)),
                      Text('${userData['streak'] ?? 0} Days 🔥', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ]),
                    Column( children: [
                      const Text('Highest', style: TextStyle(color: Colors.white70)),
                      Text('${userData['highestStreak'] ?? 0} Days 🚀', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (badges.isNotEmpty) ...[
                const Text('Badges', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 4.0,
                  children: badges.map((badgeName) => Chip(
                    avatar: const Icon(Icons.star, color: Colors.amber),
                    label: Text(badgeName == '10-day-streak' ? '10 Day Streak!' : badgeName),
                    backgroundColor: Colors.indigoAccent,
                  )).toList(),
                ),
                const SizedBox(height: 20),
              ],
              Card(
                child: TableCalendar(
                  firstDay: DateTime.utc(2024, 1, 1),
                  lastDay: DateTime.utc(2030, 12, 31),
                  focusedDay: _focusedDay,
                  calendarFormat: CalendarFormat.month,
                  headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
                  onPageChanged: (focusedDay) { _focusedDay = focusedDay; },
                  eventLoader: (day) { return completedDays.where((eventDate) => isSameDay(eventDate, day)).toList(); },
                  calendarBuilders: CalendarBuilders(
                    markerBuilder: (context, date, events) {
                      if (events.isNotEmpty) {
                        return Positioned(right: 1, bottom: 1, child: Icon(Icons.circle, color: Colors.greenAccent, size: 8.0));
                      }
                      return null;
                    },
                  ),
                ),
              ),
              const SizedBox(height: 30),
              const Text('Today\'s To-Do List', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: Text("No tasks yet! Go to the '+' page.")),
                ),
              for (int i = 0; i < tasks.length; i++)
                CheckboxListTile(
                  title: Text(tasks[i]['taskName'], style: TextStyle(decoration: tasks[i]['isDone'] ? TextDecoration.lineThrough : TextDecoration.none)),
                  value: tasks[i]['isDone'],
                  onChanged: (bool? value) { _updateTaskStatus(tasks, i, value!); },
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: allTasksCompleted ? Colors.indigoAccent : Colors.grey[800],
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: allTasksCompleted && !_isUploading ? () => _onTasksCompleted(userData) : null,
                child: _isUploading
                    ? const SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3.0),
                )
                    : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.cloud_upload_outlined),
                    SizedBox(width: 8),
                    Text('Upload Your Moon Photo'),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}