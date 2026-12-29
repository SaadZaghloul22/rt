# python3 page/build.py (from alam/server): writes public/index.html (web) and ../assets/game.html (one self-contained file for the app)
import re,base64,sys,os
URL='https://dontdrop.acc-zaghloulsaad.workers.dev'
s=open('page/page.html').read();codes=open('page/codes.txt').read().strip()
s=s.replace('@@CODES@@',codes).replace('@@DRAW@@',open('page/draw.js').read()).replace('@@EXTRA@@',open('page/extra.js').read()).replace('@@URL@@',URL)
b=lambda p:base64.b64encode(open(p,'rb').read()).decode()
def face(web):
    o=''
    for fam,pk,w in (('Lalezar','lalezar',400),('Readex Pro','readex-pro',400),('Readex Pro','readex-pro',600)):
        for sub,ur in (('arabic','U+0600-06FF,U+0750-077F,U+0870-088E,U+08A0-08FF,U+200C-200E,U+2010-2011,U+204F,U+2E41,U+FB50-FDFF,U+FE70-FEFC'),('latin','U+0000-00FF,U+0131,U+0152-0153,U+2000-206F,U+20AC,U+2122')):
            fn=f'{pk}-{sub}-{w}-normal.woff2';src=f'fonts/{fn}' if web else 'data:font/woff2;base64,'+b('public/fonts/'+fn)
            o+=f"@font-face{{font-family:'{fam}';font-weight:{w};font-display:swap;src:url({src}) format('woff2');unicode-range:{ur}}}\n"
    return o
s=re.sub(r'<link rel="preconnect".*?\n','',s);s=re.sub(r'<link rel="stylesheet" href="https://fonts.googleapis.*?>\n','',s)
web=s.replace('<style>','<style>\n'+face(True),1)
open('public/index.html','w').write(web)
app=s.replace('<style>','<style>\n'+face(False),1)
app=re.sub(r'<link rel="(icon|apple-touch-icon)".*?\n','',app);app=re.sub(r'<meta (property="og|name="twitter|name="robots).*?\n','',app)
img='data:image/webp;base64,'+b('public/flags.webp')
app=app.replace('url(flags.webp)','url('+img+')').replace('sheet.src="flags.webp"','sheet.src="'+img+'"')
assert 'flags.webp' not in app
open('../assets/game.html','w').write(app);print(len(web)//1024,'KB web',len(app)//1024,'KB app')
