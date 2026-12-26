// Local evidence shared with the reassemblable source.
import ghidra.app.script.GhidraScript;
import java.nio.file.Files;
import java.nio.file.Path;
public class AnnotateOutRun extends GhidraScript {
    public void run() throws Exception {
        String[] args=getScriptArgs();
        int n=0;
        for(String line:Files.readAllLines(Path.of(args[0]))){
            String[] fields=line.split(" ",4);
            if(!fields[0].equals(args[1])) continue;
            var addr=toAddr(Long.parseLong(fields[1],16));
            disassemble(addr);
            createLabel(addr,fields[2],true);
            setPlateComment(addr,fields[3]);
            n++;
        }
        println("OutRun anchors applied "+n);
    }
}
