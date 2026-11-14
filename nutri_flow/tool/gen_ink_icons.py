import re,os,sys
src=sys.argv[1]; out=sys.argv[2]
names={'house':'home','users':'patients','apple':'apple','clipboard-list':'plans','plus':'plus','search':'search','x':'close','chevron-left':'chevronLeft','chevron-right':'chevronRight','chevron-down':'chevronDown','arrow-left':'arrowLeft','arrow-right':'arrowRight','settings':'settings','calculator':'calculator','trash':'trash','pencil':'edit','grip-vertical':'grip','file-text':'file','share-2':'share','check':'check','circle-x':'error','info':'info','refresh-cw':'retry','user-plus':'userPlus','calendar':'calendar','clock':'clock','image':'image','upload':'upload','cup-soda':'drink','pill':'pill','lightbulb':'tip','message-square-quote':'quote','list-checks':'listChecks','book-open':'recipes','ellipsis':'more','palette':'palette','droplet':'droplet','utensils':'meal','copy':'copy','minus':'minus','sliders-horizontal':'sliders','milk':'milk','carrot':'carrot','wheat':'wheat','beef':'beef','layout-template':'layout','stamp':'stamp','undo-2':'undo','cloud-off':'offline','ruler':'ruler','weight':'weight','flame':'flame','list-plus':'listPlus','moon-star':'moon','eye':'eye','eye-off':'eyeOff','log-out':'signOut','lock':'lock','shield-check':'shield','package':'package','ban':'ban','key-round':'key','globe':'globe','bookmark':'bookmark','bookmark-check':'bookmarkCheck','hourglass':'hourglass','circle-check':'success'}
lines=["// GENERATED from Lucide (ISC licence, assets/fonts/LICENSE-lucide.txt).","// Do not edit by hand: run `python3 tool/gen_ink_icons.py <lucide/icons dir> lib/ui_v2/icons/ink_icons.dart`.","","/// Outline icon set. Each value is the inner SVG of a 24×24 Lucide icon;","/// [InkIcon] wraps it with the 1.75 stroke the design system specifies.","enum InkIcons {"]
for f,n in sorted(names.items(), key=lambda x:x[1]):
    s=open(os.path.join(src,f+'.svg')).read()
    body=re.search(r'>\s*(.*)</svg>',s,re.S).group(1)
    body=' '.join(l.strip() for l in body.strip().splitlines())
    lines.append(f"  {n}(r'{body}'),")
lines[-1]=lines[-1][:-1]+';'
lines+=["","  const InkIcons(this.body);","","  final String body;","","  /// Icons that point along the reading direction and must mirror in RTL.","  bool get isDirectional => switch (this) {","    chevronLeft || chevronRight || arrowLeft || arrowRight || undo => true,","    _ => false,","  };","}",""]
open(out,'w').write('\n'.join(lines))
