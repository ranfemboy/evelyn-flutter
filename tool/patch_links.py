p = 'android/app/src/main/AndroidManifest.xml'
s = open(p).read()
old = '<data android:scheme="evelyn"/>'
assert s.count(old) == 1, 'skema auth tidak ketemu'
s = s.replace(old, '<data android:scheme="evelyn" android:host="auth"/>')
links = '''
            <intent-filter android:autoVerify="true">
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="https" android:host="evelynn.biz.id" android:pathPattern="/........"/>
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="evelyn" android:host="playlist"/>
            </intent-filter>
        '''
k = s.index('android:name=".MainActivity"')
i = s.index('</activity>', k)
s = s[:i] + links + s[i:]
open(p, 'w').write(s)
print('links patched')
