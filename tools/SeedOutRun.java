// Seed 68000 reset and exception entry points in the physical source build.
import ghidra.app.script.GhidraScript;
public class SeedOutRun extends GhidraScript {
    public void run() throws Exception {
        for(int i=1;i<48;i++){
            int pc=getInt(toAddr(4*i));
            if(pc>=0x400 && pc<0x40000 && (pc&1)==0){
                addEntryPoint(toAddr(pc));
                if(i==1 || i==26 || i==28) createLabel(toAddr(pc),i==1?"ResetEntry":"Interrupt_"+(i-24),true);
                disassemble(toAddr(pc));
            }
        }
    }
}
