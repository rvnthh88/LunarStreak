// home_feed.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HomeFeed extends StatelessWidget {
  const HomeFeed({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LunarStreak 🌙'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      // NEW: A container for the background
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: NetworkImage("https://images.pexels.com/photos/1252890/pexels-photo-1252890.jpeg?auto=compress&cs=tinysrgb&w=1260&h=750&dpr=2"),
            fit: BoxFit.cover,
            opacity: 0.3, // Make the image subtle
          ),
        ),
        child: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('posts').orderBy('timestamp', descending: true).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) { return const Center(child: CircularProgressIndicator()); }
            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) { return const Center(child: Text("No posts yet. Be the first!")); }

            var posts = snapshot.data!.docs;
            return ListView.builder(
              itemCount: posts.length,
              itemBuilder: (context, index) {
                var postData = posts[index].data() as Map<String, dynamic>;
                return PostWidget(
                  postData: postData,
                  postId: posts[index].id,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class PostWidget extends StatefulWidget {
  final Map<String, dynamic> postData;
  final String postId;
  const PostWidget({super.key, required this.postData, required this.postId});

  @override
  State<PostWidget> createState() => _PostWidgetState();
}

class _PostWidgetState extends State<PostWidget> {
  final currentUser = FirebaseAuth.instance.currentUser!;
  // --- THIS IS THE FIX for the Like Button ---
  // These variables are now part of the widget's permanent state, not rebuilt every time.
  late bool isLiked;
  late int likeCount;

  @override
  void initState() {
    super.initState();
    // We initialize the state once when the widget is created
    List<String> likes = List<String>.from(widget.postData['likes'] ?? []);
    likeCount = likes.length;
    isLiked = likes.contains(currentUser.uid);
  }

  void toggleLike() {
    // We update the state locally FIRST for an instant UI change
    setState(() {
      isLiked = !isLiked;
      if (isLiked) {
        likeCount += 1;
      } else {
        likeCount -= 1;
      }
    });

    // Then, we send the update to Firebase in the background
    DocumentReference postRef = FirebaseFirestore.instance.collection('posts').doc(widget.postId);
    if (isLiked) {
      postRef.update({'likes': FieldValue.arrayUnion([currentUser.uid])});
    } else {
      postRef.update({'likes': FieldValue.arrayRemove([currentUser.uid])});
    }
  }

  @override
  Widget build(BuildContext context) {
    String displayName = widget.postData['displayName'] ?? widget.postData['userEmail'] ?? 'User';
    if (displayName.isEmpty) { displayName = widget.postData['userEmail'] ?? 'User'; }

    return Card(
      elevation: 4.0,
      shadowColor: Colors.indigo.withOpacity(0.5),
      margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: (widget.postData['userProfilePicUrl'] != null && widget.postData['userProfilePicUrl'].isNotEmpty)
                      ? NetworkImage(widget.postData['userProfilePicUrl'])
                      : null,
                  child: (widget.postData['userProfilePicUrl'] == null || widget.postData['userProfilePicUrl'].isEmpty)
                      ? const Icon(Icons.person) : null,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(displayName, style: const TextStyle(fontWeight: FontWeight.bold))),
                Text('${widget.postData['streak'] ?? 0} Day Streak 🔥', style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          Image.network(
            widget.postData['imageUrl'],
            height: 350,
            width: double.infinity,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, li) => (li == null) ? child : const SizedBox(height: 350, child: Center(child: CircularProgressIndicator())),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    color: isLiked ? Colors.red : Colors.grey,
                  ),
                  onPressed: toggleLike,
                ),
                Text(likeCount.toString()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}