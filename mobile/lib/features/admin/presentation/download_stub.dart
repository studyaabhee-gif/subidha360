/// Saving files is only built for the web, where admins work.
bool saveTextFile(String name, String text, String mimeType) => false;

bool saveBytesFile(String name, List<int> bytes, String mimeType) => false;
