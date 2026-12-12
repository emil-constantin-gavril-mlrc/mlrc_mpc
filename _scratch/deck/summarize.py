import json,sys
D=json.load(open('deck_data.json'))
def segs(r):
    s=r['seg']; s=s if isinstance(s,list) else [s]
    return ' | '.join(f"r={g['r']:.4g} os={g['os']} tr={g['tr']} ts={g['ts']} ess={g['ess']:.3g}" for g in s)
for st in ['lab','prj']:
    m=D[st]['model']; print('=====',st, 'eigA',m['eigA'],'eigAd',m['eigAd'],'dc',m['dcgain'],'Aio',m['Aio'],'Bio',m['Bio'],'d',m['d'],'ssVSio',m['ss_vs_io_maxdiff'])
    for k,r in D[st].items():
        if k in ('model','tuned') or k.startswith('sweep'): continue
        print(f"{k:14s} umax={r['umax_abs']:.4g} dumax={r['dumax_abs']:.4g} uviol={r['u_viol']} yviol={r['y_viol']} IAE={r['IAE']:.4g} E={r['energy']:.4g} rho={r['cl_rho']:.5g} tc={r['tc_mean_us']:.1f}us", {x:r.get(x) for x in ['qp_fail','qp_active_steps','uInf','K1','S1','T1','hi','hc']  if x in r})
        print('     ',segs(r))
    for k,r in D[st].items():
        if not k.startswith('sweep'): continue
        print(k)
        for e in (r if isinstance(r,list) else [r]):
            print('   ',{a:(round(b,5) if isinstance(b,float) else b) for a,b in e.items() if a not in ('y','u','K1')})
