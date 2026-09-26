#!/usr/bin/env python3
"""Prints the batch plan for one cluster of the scenario bank, as JSON.

Every cluster gets the same shape: 20 scenario batches (one per catalogue
family in content_catalog.py, 25 questions each, keys sc-<slug>-001..500)
and 9 general batches over the shared business areas (250 questions, keys
gb-<slug>-001..250). Marketing's plan differed only because its pilot came
first; the other five clusters were all built from this.

    python3 Scripts/bank_plan.py personalFinancialLiteracy pf personalfinancialliteracy \
        "personal finance worlds (a student's first job, a family budget, a bank account, ...)"
"""
import sys,json
sys.path.insert(0,'Scripts')
sys.dont_write_bytecode=True
import content_catalog as cc
cluster,slug,name,world=sys.argv[1:5]
fams=cc.QUESTION_FAMILIES[cluster]; assert len(fams)==20, len(fams)
out=[]; start=1
for i,f in enumerate(fams):
    out.append(dict(file=f"Scripts/bank/scenario_{name}_b{i+1:02d}.py", kind="scenario", count=25,
        focus=f'the "{f["topic"]}" family ({f["pi"]}): '+"; ".join(c[0] for c in f["concepts"]),
        pis=[f["pi"]], start=start, charts=0)); start+=25
gen=[("Emotional Intelligence, first half (EI:001 to EI:004)",["EI:001","EI:002","EI:003","EI:004"],25,0),
     ("Emotional Intelligence, second half (EI:005 to EI:007)",["EI:005","EI:006","EI:007"],25,0),
     ("Communications",["CO:001","CO:002","CO:003","CO:004","CO:005"],35,1),
     ("Economics",["EC:001","EC:002","EC:003","EC:004","EC:005","EC:006"],35,6),
     ("Quality Management",["QM:001","QM:002","QM:003","QM:004","QM:005"],25,9),
     ("Project Management and Knowledge Management",["PJ:001","PJ:002","PJ:003","PJ:004","KM:001","KM:002","KM:003"],35,6),
     ("Human Resources Management",["HR:001","HR:002","HR:003","HR:004","HR:005","HR:006"],25,2),
     ("Operations and Professional Development",["OP:001","OP:002","OP:003","PD:001","PD:002","PD:003","PD:004"],30,4),
     ("Information Management",["IM:001","IM:002","IM:003"],15,5)]
start=1
for i,(focus,pis,n,ch) in enumerate(gen):
    out.append(dict(file=f"Scripts/bank/general_{name}_b{i+1:02d}.py", kind="general", count=n, focus=focus, pis=pis, charts=ch, start=start)); start+=n
print(json.dumps(dict(cluster=cluster,slug=slug,name=name,world=world,batches=out),separators=(',',':')))
