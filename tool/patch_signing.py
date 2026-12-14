import sys, os
# Dukung build.gradle.kts (flutter >=3.27) dan build.gradle (groovy, <=3.24)
kts = 'android/app/build.gradle.kts'
gro = 'android/app/build.gradle'
if os.path.exists(kts):
    p, k = kts, True
    s = open(p).read()
    if s.count('    buildTypes {') != 1 or 'signingConfigs.getByName("debug")' not in s:
        print('GAGAL: build.gradle.kts tidak sesuai dugaan'); sys.exit(1)
    block = '''    signingConfigs {
        create("release") {
            storeFile = file("release.jks")
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
        }
    }

'''
    s = s.replace('    buildTypes {', block + '    buildTypes {', 1)
    s = s.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("release")')
else:
    p, k = gro, False
    s = open(p).read()
    if s.count('    buildTypes {') != 1 or 'signingConfig = signingConfigs.debug' not in s:
        print('GAGAL: build.gradle (groovy) tidak sesuai dugaan'); sys.exit(1)
    block = '''    signingConfigs {
        release {
            storeFile file("release.jks")
            storePassword System.getenv("KEYSTORE_PASSWORD")
            keyAlias System.getenv("KEY_ALIAS")
            keyPassword System.getenv("KEY_PASSWORD")
        }
    }

'''
    s = s.replace('    buildTypes {', block + '    buildTypes {', 1)
    s = s.replace('signingConfig = signingConfigs.debug', 'signingConfig = signingConfigs.release')
open(p, 'w').write(s)
print('OK signing dipasang (' + p + ')')
