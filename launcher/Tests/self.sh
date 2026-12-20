# The launcher replaces itself with a newer one. After window.sh, which builds the test launcher: bash launcher/Tests/self.sh
cd "$(dirname "$0")/../.."; O=build/launcher/self; rm -rf $O; mkdir -p $O/hub $O/src $O/app $O/out
dotnet build launcher/App -c Release -v q -p:Shots=true -p:BaseOutputPath=$(cygpath -m $PWD)/build/launcher/shots/ -p:BaseIntermediateOutputPath=$(cygpath -m $PWD)/build/launcher/shots-obj/ 2>&1 | grep error | sort -u
echo 'class P{static void Main(string[] a){System.IO.File.WriteAllText(System.IO.Path.Combine(System.AppDomain.CurrentDomain.BaseDirectory,"ran.txt"),string.Join(" ",a));}}' > $O/src/p.cs
/c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe -nologo -target:winexe "-out:$(cygpath -w $O/src/new.exe)" "$(cygpath -w $O/src/p.cs)"
cp build/launcher/shots/Release/net48/RMWLauncher.exe $O/app/; echo game > $O/src/RMW.exe
build/launcher/bin/Pack/Release/net48/Pack.exe out=$O/hub/v1.0.0 version=1.0.0 launcher=$O/src/new.exe launcher-version=9.0.0 $O/src/RMW.exe
python launcher/Tests/hub.py 28899 $O/hub $O/none & h=$!
sleep 1; timeout 40 $O/app/RMWLauncher.exe "$(cygpath -w $PWD/$O/out)" http://127.0.0.1:28899/o/r ws://127.0.0.1:1 self; kill $h
cmp $O/app/RMWLauncher.exe $O/src/new.exe && cat $O/out/result.txt
