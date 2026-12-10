local C=_G.DustyFinds_Phase7Before local out={}
for _,p in C.plan.newPlanters do
 local m=workspace.CanalTownAssembly.PolishPhase7[p.name] local before=m:GetPivot()
 assert(math.abs(before.Y-.45)<.001)
 m:PivotTo(before+Vector3.new(0,.97,0))
 table.insert(out,{path=m:GetFullName(),before={before:GetComponents()},after={m:GetPivot():GetComponents()},reason="Measured original Street top y=1.4; planter base y=1.42"})
end return game.HttpService:JSONEncode(out)
