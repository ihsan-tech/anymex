import java.io.File;

/** Turns a Kotatsu file made for Android into one the iPhone app can load. */
public class Convert {
    public static void main(String[] args) {
        com.anymex.desktop.PackageTools.INSTANCE.dex2jar(new File(args[0]), new File(args[1]));
        if (new File(args[1]).length() == 0) throw new RuntimeException("Nothing was converted");
    }
}
