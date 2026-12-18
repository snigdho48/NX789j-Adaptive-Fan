import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** Local owner-profile launcher catalog for Android's app_process. */
public final class GameCatalog {
    public static void main(String[] args) {
        try {
            scan();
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
}
