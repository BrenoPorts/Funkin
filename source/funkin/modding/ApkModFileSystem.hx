package funkin.modding;

#if (android && FEATURE_APK_MODS)
import haxe.io.Bytes;
import haxe.io.Path;
import polymod.fs.SysZipFileSystem;
import polymod.fs.ZipFileSystem.ZipFileSystemParams;

using StringTools;

class ApkModFileSystem extends SysZipFileSystem
{
  public static inline final INDEX_FILE:String = 'apkmods.idx';

  var apkFiles:Null<Map<String, String>> = null;

  var apkNames:Null<Map<String, String>> = null;

  var apkDirs:Null<Map<String, Array<String>>> = null;

  public function new(params:ZipFileSystemParams)
  {
    super(params);
  }

  public static function normalize(path:Null<String>):String
  {
    if (path == null) return '';
    var result:String = path.replace('\\', '/');
    while (result.startsWith('./'))
      result = result.substr(2);
    while (result.indexOf('//') != -1)
      result = result.replace('//', '/');
    if (result.endsWith('/')) result = result.substr(0, result.length - 1);
    return result;
  }

  inline function key(path:Null<String>):String
  {
    return normalize(path).toLowerCase();
  }

  function ensureIndex():Void
  {
    if (apkFiles != null) return;

    apkFiles = new Map<String, String>();
    apkNames = new Map<String, String>();
    apkDirs = new Map<String, Array<String>>();

    registerDirectory(normalize(modRoot));

    var raw:Null<Bytes> = readApkBytes(INDEX_FILE);
    if (raw != null)
    {
      for (line in raw.toString().split('\n'))
      {
        var entry:String = line.trim();
        if (entry.length == 0) continue;

        var parts:Array<String> = entry.split('\t');
        registerFile(parts[0], parts.length > 1 ? parts[1] : parts[0]);
      }
    }
    else
    {
      scanApkFolder(normalize(modRoot));
    }
  }

  function scanApkFolder(folder:String):Void
  {
    for (name in androidmanager.content.Assets.list(folder))
    {
      if (name == null || name.length == 0) continue;

      var stored:String = '$folder/$name';
      var children:Array<String> = androidmanager.content.Assets.list(stored);
      if (children.length > 0)
      {
        scanApkFolder(stored);
      }
      else
      {
        registerFile(decode(stored), stored);
      }
    }
  }

  function decode(stored:String):String
  {
    return [for (part in stored.split('/')) part.startsWith('@_') ? part.substr(1) : part].join('/');
  }

  function registerFile(logical:String, stored:String):Void
  {
    var path:String = normalize(logical);
    if (path.length == 0) return;

    apkFiles.set(path.toLowerCase(), normalize(stored));
    apkNames.set(path.toLowerCase(), path);
    registerChild(Path.directory(path), Path.withoutDirectory(path));
  }

  function registerDirectory(path:String):Void
  {
    if (path.length == 0) return;
    if (apkDirs.exists(path.toLowerCase())) return;

    apkDirs.set(path.toLowerCase(), []);
    apkNames.set(path.toLowerCase(), path);

    var parent:String = Path.directory(path);
    if (parent.length > 0) registerChild(parent, Path.withoutDirectory(path));
  }

  function registerChild(parent:String, child:String):Void
  {
    if (parent.length == 0) return;

    registerDirectory(parent);

    var children:Array<String> = apkDirs.get(parent.toLowerCase());
    if (!children.contains(child)) children.push(child);
  }

  function readApkBytes(path:String):Null<Bytes>
  {
    try
    {
      var bytes:Null<Bytes> = lime.utils.Bytes.fromFile(path);
      return bytes;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  function localExists(path:String):Bool
  {
    try
    {
      return super.exists(path);
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }

  public function apkFileExists(path:String):Bool
  {
    ensureIndex();
    return apkFiles.exists(key(path));
  }

  public function apkDirectoryExists(path:String):Bool
  {
    ensureIndex();
    return apkDirs.exists(key(path));
  }

  public override function exists(path:String):Bool
  {
    if (apkFileExists(path) || apkDirectoryExists(path)) return true;
    return localExists(path);
  }

  public override function isDirectory(path:String):Bool
  {
    if (apkDirectoryExists(path)) return true;
    if (!localExists(path)) return false;

    try
    {
      return super.isDirectory(path);
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }

  public override function readDirectory(path:String):Array<String>
  {
    var result:Array<String> = [];

    if (localExists(path))
    {
      var local:Null<Array<String>> = super.readDirectory(path);
      if (local != null) result = result.concat(local);
    }

    if (apkDirectoryExists(path))
    {
      var lowered:Array<String> = [for (item in result) item.toLowerCase()];
      for (child in apkDirs.get(key(path)))
      {
        if (!lowered.contains(child.toLowerCase())) result.push(child);
      }
    }

    return result;
  }

  public override function getFileContent(path:String):Null<String>
  {
    var bytes:Null<Bytes> = getFileBytes(path);
    return bytes != null ? bytes.toString() : null;
  }

  public override function getFileBytes(path:String):Null<Bytes>
  {
    if (localExists(path))
    {
      var local:Null<Bytes> = super.getFileBytes(path);
      if (local != null) return local;
    }

    ensureIndex();
    var stored:Null<String> = apkFiles.get(key(path));
    return stored != null ? readApkBytes(stored) : null;
  }

  public function resolveApkPath(path:String):Null<String>
  {
    ensureIndex();
    return apkFiles.get(key(path));
  }
}
#end
