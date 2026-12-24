"""Prepare six locally saved Sound takes. Supply mono-compatible masters by descriptive name."""
import argparse
import subprocess
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('folder',type=Path)
    parser.add_argument('--ffmpeg',default='ffmpeg')
    args=parser.parse_args()
    for name in ('lance','hide','block','rise','promote','siege'):
        music=name=='siege'
        # Retain natural transients on effects. Join the first 0.4 seconds under the final tail.
        filters = (['-filter_complex',
            '[0:a]asplit=2[a][b];[a]atrim=start=0.4,asetpts=PTS-STARTPTS[x];'
            '[b]atrim=end=0.4,asetpts=PTS-STARTPTS[y];'
            '[x][y]acrossfade=d=0.4:c1=qsin:c2=qsin,volume=-2dB'] if music else ['-af','volume=-3dB'])
        subprocess.run([args.ffmpeg,'-nostdin','-y','-v','error','-i',args.folder/(name+'.wav'),
            *filters,'-ac','2' if music else '1','-ar','24000','-c:a','pcm_s16le',
            ROOT/'game/assets/sound'/(name+'.wav')],check=True)

if __name__=='__main__':
    main()
