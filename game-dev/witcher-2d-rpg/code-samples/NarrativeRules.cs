using System;
using System.Linq;
using System.Collections.Generic;
namespace WhiteWolf.Interaction
{
 [Serializable] public sealed class NarrativeState
 {
  public string[] facts=Array.Empty<string>(),read=Array.Empty<string>();
  public bool Has(string id)=>Array.IndexOf(facts,id)>=0;
  public void Remember(string id){if(!Has(id))facts=facts.Concat(new[]{id}).ToArray();}
  public NarrativeState Copy()=>new NarrativeState{facts=(string[])facts.Clone(),read=(string[])read.Clone()};
 }
 public static class NarrativeRules
 {
  public sealed class ActionRule
  {
   public string Id,Requires,Flag;public int Gold,Food;
   public ActionRule(string id,string flag,string requires="",int gold=0,int food=0){Id=id;Flag=flag;Requires=requires;Gold=gold;Food=food;}
  }
  const string WageOpen="!w.guard&!w.private&!w.advance&!w.settled";
  const string StoneOpen="!t.restore&!t.relocate";
  static readonly Dictionary<string,ActionRule> rules=Build();
  public static IEnumerable<ActionRule> Actions=>rules.Values;
  static Dictionary<string,ActionRule> Build()
  {
   var d=new Dictionary<string,ActionRule>(StringComparer.Ordinal);
   void Add(string id,string flag,string condition="",int gold=0,int food=0)=>d.Add(id,new ActionRule(id,flag,condition,gold,food));
   foreach(var key in new[]{"r.rope","r.tracks","r.waste","r.body","r.net","r.seen","r.otto","r.mik","w.rope","w.sighting","w.list","w.record","w.witness","w.bag","w.mara","w.rude","t.home","t.ditch","t.slab","t.troll","t.hagen","t.pile"})Add("observe."+key,key);
   Add("river.read","r.board");Add("river.accept","r.accepted");Add("river.lure","r.lure","r.waste&r.net&!r.engaged&!r.deadA&!r.deadB");
   Add("river.engage","r.engaged");Add("river.deadA","r.deadA");Add("river.deadB","r.deadB");
   Add("river.show","r.shown","r.waste");Add("river.pay","r.paid","r.accepted&r.deadA&r.deadB",60);
   Add("river.cleanup","r.cleanup","r.shown&r.deadA&r.deadB");Add("river.inspectCleanup","r.cleanDone","r.cleanup");Add("river.bonus","r.bonus","r.paid&r.cleanDone",10);
   Add("wages.accept","w.accepted");Add("wages.hold","w.held","w.mara&"+WageOpen);
   Add("wages.verify","w.verified","w.bag&w.rope|w.bag&w.sighting");
   Add("wages.show","w.shown","w.record&w.witness");Add("wages.terms","w.terms","w.shown&"+WageOpen);
   Add("wages.guardExplain","w.guardExplained","w.mara&w.verified&"+WageOpen);
   Add("wages.guard","w.guard","w.accepted&w.verified&w.mara&w.guardExplained&"+WageOpen);
   Add("wages.guardEvidence","w.guardEvidence","w.guard&w.record&w.witness&!w.settled");
   Add("wages.guardHandover","w.guardHandover","w.guard");Add("wages.guardPay","w.settled","w.guard&w.guardHandover",20);
   Add("wages.consentPrivate","w.consentPrivate","w.mara&w.record&w.witness&w.terms&"+WageOpen);
   Add("wages.consentAdvance","w.consentAdvance","w.mara&w.record&w.witness&w.terms&"+WageOpen);
   Add("wages.private","w.private","w.accepted&w.record&w.witness&w.terms&w.consentPrivate&"+WageOpen,0,2);
   Add("wages.advance","w.advance","w.accepted&w.record&w.witness&w.terms&w.consentAdvance&"+WageOpen,-30,2);
   // Stones (2026-10-17 rework): one line of objectives, one choice. Hagen at the village fork; three clues; return the slabs or give new ones.
   Add("stones.accept","t.accepted");Add("stones.bargain","t.bargain","!t.accepted");
   Add("stones.stop","t.stop","t.troll");
   Add("stones.show","t.shown","t.home&t.ditch&t.slab");
   Add("stones.returnAgree","t.returnAgreed","t.shown&!t.newAgreed&"+StoneOpen);
   Add("stones.newAgree","t.newAgreed","t.shown&!t.returnAgreed&"+StoneOpen);
   Add("stones.restore","t.restore","t.accepted&t.returnAgreed&"+StoneOpen);
   Add("stones.returnThird","t.thirdReturned","t.restore");Add("stones.returnTwo","t.twoReturned","t.restore&t.thirdReturned");Add("stones.rebuild","t.rebuilt","t.restore&t.twoReturned");
   Add("stones.relocate","t.relocate","t.accepted&t.newAgreed&t.pile&"+StoneOpen);
   // Axii (策划案 5.6, 10-18): Stone-nose nods to the new slabs without seeing them; the same route, remembered as t.axii.
   Add("stones.axii","t.relocate","t.accepted&t.newAgreed&!t.pile&"+StoneOpen);
   Add("stones.takePile","t.pileTaken","t.relocate");Add("stones.newRoof","t.newRoof","t.relocate&t.pileTaken");
   Add("stones.clearRoad","t.road","t.restore&t.rebuilt|t.relocate&t.newRoof");Add("stones.cartGo","t.cartGo","t.road");Add("stones.cart","t.cart","t.cartGo");
   Add("stones.pay","t.paid","t.accepted&t.cart&!t.bargain",40);Add("stones.payMore","t.paid","t.accepted&t.cart&t.bargain",60);
   return d;
  }
  public static bool Apply(NarrativeState s,string action,ref int gold,int[] items)
  {
   Validate(s);
   if(gold<0||gold>100000||items==null||items.Length!=4||items.Any(x=>x<0||x>100000))return false;
   if(action=="chapter.leave")
   {
    if(s.Has("region.left"))return false;
    foreach(string q in new[]{"r","w","t"})if(s.Has(q+".accepted")&&!s.Has(q=="w"?"w.settled":q+".paid"))s.Remember(q+".left");
    s.Remember("region.left");return true;
   }
   if(s.Has("region.left")||!rules.TryGetValue(action,out var rule)||s.Has(rule.Flag)||!Test(s,rule.Requires))return false;
   if(gold+rule.Gold<0||gold+rule.Gold>100000||items[0]+rule.Food>100000)return false;
   gold+=rule.Gold;items[0]+=rule.Food;s.Remember(rule.Flag);
   if(action=="wages.private"||action=="wages.advance")s.Remember("w.settled");
   if(action=="stones.axii")s.Remember("t.axii");
   return true;
  }
  public static bool Can(NarrativeState s,string action,int gold,int[] items)
  {return Apply(s.Copy(),action,ref gold,(int[])items.Clone());}
  public static bool Test(NarrativeState s,string condition)
  {
   if(string.IsNullOrWhiteSpace(condition))return true;
   int p=0;
   void White(){while(p<condition.Length&&char.IsWhiteSpace(condition[p]))p++;}
   bool Atom(){White();if(p>=condition.Length)throw new ArgumentException("Incomplete condition");if(condition[p]=='!'){p++;return !Atom();}if(condition[p]=='('){p++;bool v=Or();White();if(p>=condition.Length||condition[p++]!=')')throw new ArgumentException("Unclosed condition");return v;}int start=p;while(p<condition.Length&&(char.IsLetterOrDigit(condition[p])||condition[p]=='.'||condition[p]=='_'||condition[p]=='-'))p++;if(p==start)throw new ArgumentException("Invalid condition token");return s.Has(condition.Substring(start,p-start));}
   bool And(){bool v=Atom();White();while(p<condition.Length&&condition[p]=='&'){p++;bool rhs=Atom();v=v&&rhs;White();}return v;}
   bool Or(){bool v=And();White();while(p<condition.Length&&condition[p]=='|'){p++;bool rhs=And();v=v||rhs;White();}return v;}
   bool result=Or();White();if(p!=condition.Length)throw new ArgumentException("Trailing condition");return result;
  }
  public static void Validate(NarrativeState s)
  {
   if(s==null||s.facts==null||s.read==null||s.facts.Length>512||s.read.Length>512)throw new ArgumentException("Narrative state invalid");
   foreach(var list in new[]{s.facts,s.read})if(list.Any(v=>string.IsNullOrWhiteSpace(v)||v.Length>120||v.Any(c=>!char.IsLetterOrDigit(c)&&c!='.'&&c!='_'&&c!='-'))||list.Distinct().Count()!=list.Length)throw new ArgumentException("Narrative ID invalid");
   if(new[]{"w.guard","w.private","w.advance"}.Count(s.Has)>1||s.Has("t.restore")&&s.Has("t.relocate"))throw new ArgumentException("Narrative routes conflict");
  }
 }
}
