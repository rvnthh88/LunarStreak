const admin = require("firebase-admin");
const { onSchedule } = require("firebase-functions/v2/scheduler"); // NEW: The correct import for scheduled functions
const { logger } = require("firebase-functions");

admin.initializeApp();

// NEW: This is the updated syntax for a scheduled function.
exports.deleteOldPosts = onSchedule("every 24 hours", async (event) => {
  const now = admin.firestore.Timestamp.now();
  const twentyFourHoursAgo = admin.firestore.Timestamp.fromMillis(
    now.toMillis() - 24 * 60 * 60 * 1000
  );

  const postsRef = admin.firestore().collection("posts");
  const oldPostsQuery = postsRef.where("timestamp", "<=", twentyFourHoursAgo);

  const snapshot = await oldPostsQuery.get();

  if (snapshot.empty) {
    logger.log("No old posts to delete.");
    return null;
  }

  const batch = admin.firestore().batch();
  snapshot.docs.forEach((doc) => {
    batch.delete(doc.ref);
  });

  await batch.commit();
  logger.log(`Deleted ${snapshot.size} old posts.`);
  return null;
});