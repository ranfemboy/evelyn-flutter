import sys
p = 'android/app/build.gradle.kts'
s = open(p).read()
if s.count('    buildTypes {') != 1 or 'signingConfigs.getByName("debug")' not in s:
    print('GAGAL: build.gradle.kts tidak sesuai dugaan, kirim isinya ke Claude')
    sys.exit(1)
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
open(p, 'w').write(s)
print('OK signing dipasang')
