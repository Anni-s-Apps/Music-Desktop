/// Cloud sync is disabled in the standalone desktop player.
class MusicCloudSync {
  static Future<bool> hasCloudSyncAccess() async => false;
  static Future<bool> uploadPlaylistToCloud(String playlistName) async => false;
  static Future<int> syncAllPlaylistsToCloud() async => 0;
  static Future<void> deleteCloudPlaylist(String playlistName) async {}
  static Future<int> syncPlaylistsFromCloud() async => 0;
  static Future<void> removeArtist(String name) async {}
  static Future<int> syncArtistsFromCloud() async => 0;
}
