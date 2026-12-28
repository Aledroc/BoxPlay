extends RefCounted
## Solve only from the displayed relation list, not the generated answer.
static func unique_solution(panel:Control)->Array[int]:
	if panel.puzzle.kind!="audit":return []
	var solution:Array[int]=[]
	var found:=0
	for a in 4:
		for b in 4:
			if a==b:continue
			for c in 4:
				if c in [a,b]:continue
				var d:=6-a-b-c
				var candidate:Array[int]=[a,b,c,d]
				if panel.audit_rule_count(candidate,panel.puzzle.rules)==panel.puzzle.rules.size():
					solution=candidate;found+=1
	return solution if found==1 else []

static func solve(panel:Control,mouse:=false)->bool:
	var solution:=unique_solution(panel)
	if solution.size()!=4:return false
	for i in 4:
		var j:int=panel.puzzle.values.find(solution[i])
		if j==i:continue
		if mouse:
			panel._audit_choose(i);panel._audit_choose(j)
		else:
			while panel.cursor<j:panel.command("down")
			while panel.cursor>j:panel.command("up")
			for _k in range(j-i):panel.command("left")
	if panel.puzzle.values!=solution:return false
	panel.command("confirm")
	return bool(panel.puzzle.solved) and not panel.visible
