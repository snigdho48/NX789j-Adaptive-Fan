import java.io.ByteArrayOutputStream;
import java.lang.reflect.InvocationTargetException;
import java.util.Base64;
import java.lang.reflect.Method;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** Local owner-profile launcher catalog for Android's app_process. */
public final class GameCatalog {
    public static void main(String[] args) {
        try {
            if (args.length>0 && args[0].equals("assets")) assets(args);
            else scan();
        } catch (Exception failure) {
            Throwable cause = failure instanceof InvocationTargetException
                    ? failure.getCause() : failure;
            System.err.println("Game catalog unavailable: " + cause);
            System.exit(1);
        }
        System.exit(0);
    }

    private static void scan() throws ReflectiveOperationException {
        Class.forName("android.os.Looper").getMethod("prepareMainLooper").invoke(null);
        Class<?> activityThread = Class.forName("android.app.ActivityThread");
        Object thread = activityThread.getMethod("systemMain").invoke(null);
        Object context = activityThread.getMethod("getSystemContext").invoke(thread);
        Class<?> contextType = Class.forName("android.content.Context");
        Object pm = contextType.getMethod("getPackageManager").invoke(context);
        Class<?> pmType = Class.forName("android.content.pm.PackageManager");
        Class<?> intentType = Class.forName("android.content.Intent");
        Object intent = intentType.getConstructor(String.class).newInstance("android.intent.action.MAIN");
        intentType.getMethod("addCategory", String.class).invoke(intent, "android.intent.category.LAUNCHER");
        Method query = pmType.getMethod("queryIntentActivitiesAsUser", intentType, int.class, int.class);
        Class<?> resolveType = Class.forName("android.content.pm.ResolveInfo");
        Class<?> componentType = Class.forName("android.content.pm.ComponentInfo");
        Class<?> itemType = Class.forName("android.content.pm.PackageItemInfo");
        Class<?> appType = Class.forName("android.content.pm.ApplicationInfo");
        Method loadLabel = itemType.getMethod("loadLabel", pmType);
        Set<String> seen = new HashSet<>();

        for (Object resolved : (List<?>) query.invoke(pm, intent, 0, 0)) {
            Object activity = resolveType.getField("activityInfo").get(resolved);
            Object app = componentType.getField("applicationInfo").get(activity);
            String name = (String) itemType.getField("packageName").get(app);
            if (name.length() > 160 || !name.matches("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+")
                    || !seen.add(name)) continue;
            boolean game = appType.getField("category").getInt(app) == 0;
            Object label;
            try {
                label = loadLabel.invoke(app, pm);
            } catch (ReflectiveOperationException | RuntimeException failure) {
                label = null;
            }
            String title = label == null ? name : label.toString().replaceAll("[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]", " ").trim();
            if (title.isEmpty()) title = name;
            if (title.length() > 120) title = title.substring(0, 120);
            System.out.println(name + "\t" + (game ? "1" : "0") + "\t" + title);
        }
    }

    private static void assets(String[] args) throws ReflectiveOperationException {
        Class.forName("android.os.Looper").getMethod("prepareMainLooper").invoke(null);
        Class<?> threadType = Class.forName("android.app.ActivityThread");
        Object thread = threadType.getMethod("systemMain").invoke(null);
        Object context = threadType.getMethod("getSystemContext").invoke(thread);
        Object pm = Class.forName("android.content.Context").getMethod("getPackageManager").invoke(context);
        Class<?> pmType = Class.forName("android.content.pm.PackageManager");
        Class<?> item = Class.forName("android.content.pm.PackageItemInfo");
        Method info = pmType.getMethod("getApplicationInfo", String.class, int.class);
        Method label = item.getMethod("loadLabel", pmType);
        Method loadIcon = item.getMethod("loadIcon", pmType);
        Class<?> bitmap = Class.forName("android.graphics.Bitmap");
        Class<?> config = Class.forName("android.graphics.Bitmap$Config");
        Class<?> format = Class.forName("android.graphics.Bitmap$CompressFormat");
        Class<?> canvas = Class.forName("android.graphics.Canvas");
        Class<?> drawable = Class.forName("android.graphics.drawable.Drawable");
        Object argb = config.getField("ARGB_8888").get(null);
        Object png = format.getField("PNG").get(null);
        for (int idx=1; idx<args.length && idx<=12; idx++) {
            String pkg=args[idx];
            if (pkg.length()>160 || !(pkg.equals("android") ||
                    pkg.matches("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+"))) continue;
            try {
                Object app=info.invoke(pm,pkg,0);
                Object labelRaw=label.invoke(app,pm);
                String title=labelRaw==null?pkg:labelRaw.toString().replaceAll("[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]", " ").trim();
                if(title.isEmpty())title=pkg;
                if(title.length()>120)title=title.substring(0,120);
                String data="";
                try {
                    Object icon=loadIcon.invoke(app,pm);
                    if(icon!=null){
                        final int size=36;
                        Object pixels=bitmap.getMethod("createBitmap",int.class,int.class,config).invoke(null,size,size,argb);
                        Object page=canvas.getConstructor(bitmap).newInstance(pixels);
                        drawable.getMethod("setBounds",int.class,int.class,int.class,int.class).invoke(icon,0,0,size,size);
                        drawable.getMethod("draw",canvas).invoke(icon,page);
                        ByteArrayOutputStream out=new ByteArrayOutputStream();
                        Object ok=bitmap.getMethod("compress",format,int.class,java.io.OutputStream.class).invoke(pixels,png,100,out);
                        if(Boolean.TRUE.equals(ok)&&out.size()<=8192)data=Base64.getEncoder().encodeToString(out.toByteArray());
                        bitmap.getMethod("recycle").invoke(pixels);
                    }
                } catch (ReflectiveOperationException | RuntimeException ignored) { /* label still available */ }
                System.out.println(pkg+"\t"+title+"\t"+data);
            } catch (ReflectiveOperationException | RuntimeException ignored) { /* unavailable entry */ }
        }
    }
}
