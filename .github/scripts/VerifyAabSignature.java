import java.io.InputStream;
import java.io.OutputStream;
import java.security.CodeSigner;
import java.security.MessageDigest;
import java.security.cert.Certificate;
import java.util.HexFormat;
import java.util.Locale;
import java.util.jar.JarFile;

class VerifyAabSignature {
    public static void main(String[] args) throws Exception {
        MessageDigest sha256 = MessageDigest.getInstance("SHA-256");
        int verifiedEntries = 0;
        try (JarFile jar = new JarFile(args[0], true)) {
            var entries = jar.entries();
            while (entries.hasMoreElements()) {
                var entry = entries.nextElement();
                String name = entry.getName().toUpperCase(Locale.ROOT);
                if (entry.isDirectory() ||
                    name.matches("META-INF/(MANIFEST\\.MF|[^/]+\\.(SF|RSA|DSA|EC)|SIG-[^/]+)")) {
                    continue;
                }
                // JarFile verifies the digest and assigns signers after EOF.
                try (InputStream stream = jar.getInputStream(entry)) {
                    stream.transferTo(OutputStream.nullOutputStream());
                }
                CodeSigner[] signers = entry.getCodeSigners();
                if (signers == null || signers.length != 1) {
                    throw new SecurityException("Expected exactly one verified signer for " + entry.getName());
                }
                Certificate signer = signers[0].getSignerCertPath().getCertificates().get(0);
                String fingerprint = HexFormat.of().formatHex(sha256.digest(signer.getEncoded()));
                if (!fingerprint.equalsIgnoreCase(args[1])) {
                    throw new SecurityException("Unexpected signing certificate for " + entry.getName());
                }
                verifiedEntries++;
            }
        }
        if (verifiedEntries == 0) {
            throw new SecurityException("The AAB has no verified entries.");
        }
    }
}
