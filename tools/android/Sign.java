import com.android.apksig.ApkSigner;
import com.android.apksig.ApkVerifier;
import com.android.apksig.KeyConfig;
import com.android.apksig.internal.apk.AndroidBinXmlParser;
import java.io.File;
import java.nio.ByteBuffer;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.HexFormat;
import java.util.List;
import java.util.zip.ZipFile;

class Sign {
    static void checkManifest(File apk) throws Exception {
        try (var zip = new ZipFile(apk)) {
            var data = zip.getInputStream(zip.getEntry("AndroidManifest.xml")).readAllBytes();
            var xml = new AndroidBinXmlParser(ByteBuffer.wrap(data));
            boolean packageOk = false, orientationOk = false;
            while (xml.next() != AndroidBinXmlParser.EVENT_END_DOCUMENT) {
                if (xml.getEventType() != AndroidBinXmlParser.EVENT_START_ELEMENT) continue;
                for (int i = 0; i < xml.getAttributeCount(); i++) {
                    String key = xml.getAttributeName(i);
                    if ("manifest".equals(xml.getName()) && "package".equals(key)) {
                        String name = xml.getAttributeStringValue(i);
                        System.out.println("package=" + name);
                        packageOk = "org.crownofashes.m11.debug".equals(name);
                    }
                    if ("activity".equals(xml.getName()) && "screenOrientation".equals(key)) {
                        int value = xml.getAttributeIntValue(i);
                        System.out.println("orientation=" + value);
                        orientationOk |= value == 0 || value == 4 || value == 10 || value == 13;
                    }
                    if ("uses-sdk".equals(xml.getName())) {
                        System.out.println(key + "=" + xml.getAttributeIntValue(i));
                    }
                }
            }
            if (!packageOk || !orientationOk) throw new IllegalStateException("Unexpected Android manifest");
        }
    }

    public static void main(String[] args) throws Exception {
        char[] password = System.getenv("COA_LOCAL_PASS").toCharArray();
        var store = KeyStore.getInstance(new File(args[0]), password);
        var cert = (X509Certificate) store.getCertificate("coa");
        File apk = new File(args[1]);
        if (args.length == 3) {
            var key = (PrivateKey) store.getKey("coa", password);
            var signer = new ApkSigner.SignerConfig.Builder("COA", new KeyConfig.Jca(key), List.of(cert)).build();
            new ApkSigner.Builder(List.of(signer)).setInputApk(new File(args[2]))
                .setOutputApk(apk).setV4SigningEnabled(false).build().sign();
        }
        var result = new ApkVerifier.Builder(apk).build().verify();
        if (!result.isVerified() || !result.isVerifiedUsingV2Scheme()
                || !result.getSignerCertificates().equals(List.of(cert))) {
            throw new SecurityException("Invalid APK signature or signer " + result.getErrors());
        }
        checkManifest(apk);
        System.out.println("APK_OK v2=true v3=" + result.isVerifiedUsingV3Scheme()
            + " cert_sha256=" + HexFormat.of().formatHex(
                MessageDigest.getInstance("SHA-256").digest(cert.getEncoded())));
    }
}
