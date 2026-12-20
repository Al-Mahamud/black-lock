# Extra R8 rules for release builds.

# WorkManager (pulled in by AdMob) creates its Room database (WorkDatabase_Impl) by reflection.
# The old Room 2.2.5 rule keeps the class but, under R8 full mode, not its constructor, so the
# app crashed at start with "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
