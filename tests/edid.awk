# Synthetic GSM base block with serial TEST123 and optional CTA HDMI VSDB.
function output(   i,sum) {
    for (i=0; i<127; i++) { printf "%02x",b[i]; sum+=b[i] }
    printf "%02x", ((256 - (sum%256))%256 + bad)%256
}
BEGIN {
    printf "\"EDID\" = <"
    for (i=1;i<=6;i++) b[i]=255
    b[8]=30; b[9]=109; b[18]=1; b[19]=4
    b[20]=mode=="dp1"?197:(mode=="unknown"?128:194)
    b[57]=255
    b[59]=84; b[60]=69; b[61]=83; b[62]=84
    b[63]=49; b[64]=50; b[65]=51; b[66]=10
    b[126]=(mode=="hdmi1" || mode=="hdmi2" || mode=="indirect")
    output()
    if (b[126]) {
        for (i in b) delete b[i]
        b[0]=2; b[1]=3; b[2]=10; b[4]=101
        b[5]=3; b[6]=12; b[8]=(mode=="hdmi2"?32:(mode=="indirect"?17:16))
        output()
    }
    print ">"
}
