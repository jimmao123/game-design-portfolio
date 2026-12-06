using System;

namespace WhiteWolf.Combat
{
 // Deterministic encounter rules; presentation and physics never decide an ending.
 public sealed class BossBattleRules
 {
  public int Health{get;private set;}=260;
  public float Remaining{get;private set;}=180;
  public float Stagger{get;private set;}
  public float Window{get;private set;}
  public bool MethodKnown{get;}
  public bool TruthKnown{get;}
  public bool ChainA{get;private set;}
  public bool ChainB{get;private set;}
  public string State{get;private set;}="Combat";
  public string Result{get;private set;}="";
  public string Failure{get;private set;}="";
  public string Interaction{get;private set;}="";
  public float InteractionProgress{get;private set;}
  public float InteractionDuration=>Interaction=="Execute"?1:Interaction=="Coffin"?1.5f:1.2f;
  public bool Finished=>State=="Failed"||State=="Success";
  float sinceInfluence;
  public BossBattleRules(bool methodKnown,bool truthKnown){MethodKnown=methodKnown;TruthKnown=truthKnown;}
  public static BossBattleRules Completed(bool method,bool truth,string result)
  {
   if(result!="ENDING_KILL"&&result!=(truth?"ENDING_LIFT_CONTEXT":"ENDING_LIFT_UNKNOWN"))throw new ArgumentException("Invalid ending");
   if(result!="ENDING_KILL"&&!method)throw new ArgumentException("Cure requires a known method");
   var rules=new BossBattleRules(method,truth);if(result!="ENDING_KILL")rules.ChainA=rules.ChainB=true;else rules.Health=0;rules.Succeed(result);return rules;
  }
  public void Hit(int damage,float stagger)
  {
   if(Finished||damage<=0)return;
   int before=Health;Health=Math.Max(39,Health-damage);
   AddStagger(stagger);
   if(Health<=39&&(before>39||State=="Combat"))
   {CancelInteraction();State="Executable";Window=5;}
  }
  public void AddStagger(float amount)
  {
   if(Finished||amount<=0)return;sinceInfluence=0;
   if(State!="Combat"&&State!="Executable")return;
   Stagger=Math.Min(100,Stagger+amount);
   if(Stagger>=100){CancelInteraction();State="Staggered";Window=4.5f;Stagger=0;}
  }
  public bool CanInteract(string kind)
  {
   if(Finished)return false;
   if(kind=="Execute")return State=="Executable";
   if(!MethodKnown||State!="Staggered")return false;
   return kind=="ChainA"?!ChainA:kind=="ChainB"?ChainA&&!ChainB:kind=="Coffin"&&ChainA&&ChainB;
  }
  public bool BeginInteraction(string kind)
  {if(Interaction.Length>0||!CanInteract(kind))return false;Interaction=kind;InteractionProgress=0;return true;}
  public void CancelInteraction(){Interaction="";InteractionProgress=0;}
  public void Tick(float delta,bool playerDead,bool paused,bool held,bool near)
  {
   if(Finished||paused)return;
   delta=Math.Max(0,delta);
   if(playerDead){Fail("Death");return;}
   Remaining=Math.Max(0,Remaining-delta);
   if(Remaining<=0){Fail("Timeout");return;}
   if(Interaction.Length>0)
   {
    if(!held||!near)CancelInteraction();
    else
    {
     InteractionProgress+=delta;
     if(InteractionProgress>=InteractionDuration)
     {
      string done=Interaction;CancelInteraction();
      if(done=="Execute")Succeed("ENDING_KILL");
      else if(done=="Coffin")Succeed(TruthKnown?"ENDING_LIFT_CONTEXT":"ENDING_LIFT_UNKNOWN");
      else{if(done=="ChainA")ChainA=true;else ChainB=true;State="Combat";Window=0;Stagger=0;}
     }
     return;
    }
   }
   if(State=="Staggered"||State=="Executable")
   {Window=Math.Max(0,Window-delta);if(Window<=0)State="Combat";}
   else
   {float decay=Math.Max(0,sinceInfluence+delta-6)-Math.Max(0,sinceInfluence-6);sinceInfluence+=delta;Stagger=Math.Max(0,Stagger-decay*(ChainA?3:5));}
  }
  void Fail(string reason){CancelInteraction();State="Failed";Failure=reason;}
  void Succeed(string ending){CancelInteraction();State="Success";Result=ending;}
 }
}
