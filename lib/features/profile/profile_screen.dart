import 'package:flutter/material.dart';
import '../../shared/models/app_state.dart';
import 'cloud_sync_screen.dart';
import 'cloud_sync_service.dart';
import 'privacy_screen.dart';
import 'profile_goals_store.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState()=>_ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  TextEditingController? name,weight,target,calories,protein,waterTarget,customWait,customWaterReminder;
  List<String> goals=[];
  String? primaryGoal,activity,style;
  int? workoutDays;
  bool keepKosher=true;
  bool separateMeatDairy=true;
  int waitMinutes=360;
  int waterReminderMinutes=0;
  TimeOfDay dayStart=const TimeOfDay(hour:5,minute:0);
  bool initialized=false;

  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    if(initialized)return;
    initialized=true;
    final s=AppStateScope.of(context);
    name=TextEditingController(text:s.firstName);
    weight=TextEditingController(text:s.currentWeight.toStringAsFixed(1));
    target=TextEditingController(text:s.targetWeight.toStringAsFixed(1));
    calories=TextEditingController(text:'${s.calorieTarget}');
    protein=TextEditingController(text:'${s.proteinTarget}');
    waterTarget=TextEditingController(text:'${s.waterTarget}');
    customWait=TextEditingController(text:'${s.meatWaitMinutes}');
    customWaterReminder=TextEditingController(text:'${s.waterReminderMinutes}');
    goals=[s.primaryGoal];
    primaryGoal=s.primaryGoal;
    activity=s.activityLevel; style=s.eatingStyle;
    workoutDays=s.workoutDaysPerWeek;
    keepKosher=s.kosherEnabled;
    separateMeatDairy=s.meatDairySeparationEnabled;
    waitMinutes=s.meatWaitMinutes;
    waterReminderMinutes=s.waterReminderMinutes;
    dayStart=TimeOfDay(
      hour:s.dayStartMinutes~/60,
      minute:s.dayStartMinutes.remainder(60),
    );
    _loadGoals(s.primaryGoal);
  }

  Future<void> _loadGoals(String fallbackGoal) async {
    final saved=await ProfileGoalsStore.load(fallbackGoal:fallbackGoal);
    if(!mounted)return;
    setState((){
      goals=saved;
      primaryGoal=ProfileGoalsStore.resolvePrimaryGoal(
        saved,
        preferred:primaryGoal??fallbackGoal,
      );
    });
  }

  Future<void> _pickDayStart() async {
    final picked=await showTimePicker(
      context:context,
      initialTime:dayStart,
      helpText:'בחר שעת תחילת היום',
      cancelText:'ביטול',
      confirmText:'אישור',
    );
    if(picked!=null && mounted)setState(()=>dayStart=picked);
  }

  String get _dayStartLabel {
    final h=dayStart.hour.toString().padLeft(2,'0');
    final m=dayStart.minute.toString().padLeft(2,'0');
    return '$h:$m';
  }

  @override
  void dispose(){
    for(final c in [name,weight,target,calories,protein,waterTarget,customWait,customWaterReminder]){c?.dispose();}
    super.dispose();
  }

  Future<void> _confirmSignOut() async {
    // useRootNavigator:false -- this screen uses a non-root Navigator
    // (rule #14), so a root dialog would be popped from the wrong stack.
    final confirmed=await showDialog<bool>(
      context:context,
      useRootNavigator:false,
      builder:(dialogContext)=>AlertDialog(
        title:const Text('להתנתק מהחשבון?'),
        content:const Text(
          'העותק המקומי של הנתונים נשאר במכשיר הזה. כדי להמשיך תצטרך להתחבר שוב.',
        ),
        actions:[
          TextButton(
            onPressed:()=>Navigator.pop(dialogContext,false),
            child:const Text('ביטול'),
          ),
          FilledButton(
            onPressed:()=>Navigator.pop(dialogContext,true),
            child:const Text('התנתק'),
          ),
        ],
      ),
    );
    if(confirmed!=true) return;
    await CloudSyncService.signOut();
  }

  @override
  Widget build(BuildContext context){
    final s=AppStateScope.of(context);
    const waits=<int,String>{
      0:'ללא טיימר המתנה',
      60:'שעה',
      180:'3 שעות',
      300:'5 שעות',
      360:'6 שעות',
      -1:'זמן מותאם אישית',
    };
    final selectedWait=waits.containsKey(waitMinutes)?waitMinutes:-1;
    const waterReminders=<int,String>{
      0:'ללא',
      30:'30 דק׳',
      60:'שעה',
      120:'שעתיים',
      -1:'מותאם אישית',
    };
    final selectedWaterReminder=
        waterReminders.containsKey(waterReminderMinutes)?waterReminderMinutes:-1;
    final selectedPrimary=ProfileGoalsStore.resolvePrimaryGoal(
      goals,
      preferred:primaryGoal??s.primaryGoal,
    );

    return Scaffold(
      appBar:AppBar(title:const Text('הפרופיל והיעדים שלי')),
      body:ListView(
        padding:const EdgeInsets.all(16),
        children:[
          Card(
            child:ListTile(
              leading:const Icon(Icons.cloud_sync_outlined),
              title:const Text('חשבון וסנכרון בין מכשירים'),
              subtitle:const Text(
                'סנכרון אוטומטי של הפרופיל, הארוחות, המזווה, הקניות והמזונות האישיים.',
              ),
              trailing:const Icon(Icons.chevron_left),
              onTap:()=>Navigator.push(
                context,
                MaterialPageRoute(builder:(_)=>CloudSyncScreen(state:s)),
              ),
            ),
          ),
          Card(
            child:ListTile(
              leading:const Icon(Icons.privacy_tip_outlined),
              title:const Text('פרטיות ונתונים'),
              subtitle:const Text('מה נשמר, מה נשלח ולאן.'),
              trailing:const Icon(Icons.chevron_left),
              onTap:()=>Navigator.push(
                context,
                MaterialPageRoute(builder:(_)=>const PrivacyScreen()),
              ),
            ),
          ),
          Card(
            child:ListTile(
              leading:const Icon(Icons.logout),
              title:const Text('התנתקות'),
              subtitle:const Text('הנתונים נשארים במכשיר הזה.'),
              onTap:_confirmSignOut,
            ),
          ),
          const SizedBox(height:12),
          _f(name!,'שם פרטי'),
          Row(children:[
            Expanded(child:_f(weight!,'משקל נוכחי (ק״ג)',number:true)),
            const SizedBox(width:10),
            Expanded(child:_f(target!,'יעד משקל (ק״ג)',number:true)),
          ]),
          Text('המטרות שלי',style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:4),
          const Text('אפשר לבחור יותר ממטרה אחת. ירידה במשקל ושמירה על המשקל אינן נבחרות יחד.'),
          const SizedBox(height:8),
          Wrap(
            spacing:8,
            runSpacing:8,
            children:ProfileGoalsStore.options.map((goal)=>FilterChip(
              // The primary goal is marked on its own chip so it is clear
              // which one the dropdown below refers to (display only).
              label:Text(goal==selectedPrimary?'$goal · ראשית':goal),
              // The theme's chipTheme.labelStyle is a fixed navy, which
              // matches selectedColor (also navy) -- without this override
              // a selected chip's label is invisible (navy text on navy).
              labelStyle:goals.contains(goal)
                  ?const TextStyle(color:Colors.white,fontFamily:'Rubik',fontSize:13.5,fontWeight:FontWeight.w500)
                  :null,
              selected:goals.contains(goal),
              onSelected:(_)=>setState((){
                goals=ProfileGoalsStore.toggleGoal(goals,goal);
                primaryGoal=ProfileGoalsStore.resolvePrimaryGoal(
                  goals,
                  preferred:primaryGoal??goal,
                );
              }),
            )).toList(),
          ),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(
            key:ValueKey('primary_goal_${selectedPrimary}_${goals.join('_')}'),
            initialValue:selectedPrimary,
            decoration:const InputDecoration(
              labelText:'מטרה ראשית',
              helperText:'כשיש כמה מטרות, זו המטרה שמקבלת עדיפות בהחלטות ובהמלצות.',
              border:OutlineInputBorder(),
            ),
            items:goals
                .map((v)=>DropdownMenuItem(value:v,child:Text(v)))
                .toList(),
            onChanged:(v){
              if(v!=null)setState(()=>primaryGoal=v);
            },
          ),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(
            initialValue:activity,
            decoration:const InputDecoration(labelText:'רמת פעילות גופנית',border:OutlineInputBorder()),
            items:['נמוכה','בינונית','גבוהה']
                .map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
            onChanged:(v)=>setState(()=>activity=v),
          ),
          const SizedBox(height:12),
          DropdownButtonFormField<int>(
            initialValue:workoutDays,
            decoration:const InputDecoration(labelText:'מספר אימונים בשבוע',border:OutlineInputBorder()),
            items:List.generate(7,(i)=>i+1).map((v)=>DropdownMenuItem(value:v,child:Text('$v'))).toList(),
            onChanged:(v)=>setState(()=>workoutDays=v),
          ),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(
            initialValue:style,
            decoration:const InputDecoration(labelText:'סגנון אכילה',border:OutlineInputBorder()),
            items:['רגיל','ים תיכוני','דל פחמימות']
                .map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
            onChanged:(v)=>setState(()=>style=v),
          ),
          const SizedBox(height:12),
          Row(children:[
            Expanded(child:_f(calories!,'יעד קלוריות יומי',number:true)),
            const SizedBox(width:10),
            Expanded(child:_f(protein!,'יעד חלבון (גרם)',number:true)),
          ]),
          _f(waterTarget!,'יעד כוסות מים ליום',number:true),
          OutlinedButton.icon(
            onPressed:(){
              final profileWeight=double.tryParse(weight!.text.replaceAll(',','.'))??s.currentWeight;
              calories!.text='${ProfileGoalsStore.suggestedCalories(
                weightKg:profileWeight,
                activityLevel:activity??s.activityLevel,
                goals:goals,
                primaryGoal:selectedPrimary,
              )}';
              protein!.text='${ProfileGoalsStore.suggestedProtein(
                weightKg:profileWeight,
                goals:goals,
              )}';
              waterTarget!.text='${ProfileGoalsStore.suggestedWaterCups(
                weightKg:profileWeight,
                activityLevel:activity??s.activityLevel,
              )}';
              setState((){});
            },
            icon:const Icon(Icons.auto_awesome),
            label:const Text('חשב לי הצעה לפי הפרופיל'),
          ),
          const SizedBox(height:18),
          Text('הגדרות היום',style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:6),
          Card(
            child:ListTile(
              leading:const Icon(Icons.schedule),
              title:const Text('שעת תחילת היום שלי'),
              subtitle:const Text('מים, צעדים, ארוחות והאימון היומי יתחילו יום חדש בשעה הזאת. ברירת המחדל היא 05:00.'),
              trailing:Text(_dayStartLabel,style:const TextStyle(fontWeight:FontWeight.w800)),
              onTap:_pickDayStart,
            ),
          ),
          const SizedBox(height:18),
          Text('תזכורת שתייה',style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:6),
          const Text(
            'תזכורת בתוך האפליקציה בלבד, כשהיא פתוחה — לא התראה לטלפון, ולא פועלת ברקע.',
          ),
          const SizedBox(height:8),
          Wrap(
            spacing:8,
            runSpacing:8,
            children:waterReminders.entries.map((e)=>ChoiceChip(
              label:Text(e.value),
              labelStyle:selectedWaterReminder==e.key
                  ?const TextStyle(color:Colors.white,fontFamily:'Rubik',fontSize:13.5,fontWeight:FontWeight.w500)
                  :null,
              selected:selectedWaterReminder==e.key,
              onSelected:(_)=>setState(()=>waterReminderMinutes=e.key),
            )).toList(),
          ),
          if(waterReminderMinutes==-1)...[
            const SizedBox(height:10),
            TextField(
              controller:customWaterReminder,
              keyboardType:TextInputType.number,
              decoration:const InputDecoration(
                labelText:'תדירות מותאמת בדקות (לדוגמה 45)',
                border:OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height:18),
          Text('כשרות',style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:6),
          SwitchListTile(
            value:keepKosher,
            title:const Text('אני רוצה שהאפליקציה תשמור עבורי על כשרות'),
            subtitle:const Text('מזון לא כשר או שכשרותו לא ידועה לא יוצע אוטומטית.'),
            onChanged:(v)=>setState(()=>keepKosher=v),
          ),
          if(keepKosher)...[
            SwitchListTile(
              value:separateMeatDairy,
              title:const Text('הפרדה בין בשר לחלב'),
              onChanged:(v)=>setState(()=>separateMeatDairy=v),
            ),
            if(separateMeatDairy)...[
              const SizedBox(height:6),
              DropdownButtonFormField<int>(
                initialValue:selectedWait,
                decoration:const InputDecoration(
                  labelText:'זמן המתנה מבשר לחלב',
                  border:OutlineInputBorder(),
                ),
                items:waits.entries
                    .map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
                onChanged:(v)=>setState((){
                  if(v==null){
                    return;
                  }
                  if(v>=0){
                    waitMinutes=v;
                  } else {
                    waitMinutes=-1;
                  }
                }),
              ),
              if(waitMinutes==-1)...[
                const SizedBox(height:10),
                TextField(
                  controller:customWait,
                  keyboardType:TextInputType.number,
                  decoration:const InputDecoration(
                    labelText:'זמן מותאם בדקות (לדוגמה 360)',
                    border:OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ],
          const SizedBox(height:16),
          FilledButton(
            onPressed:() async {
              final finalWait=waitMinutes==-1
                  ? (int.tryParse(customWait!.text)??360)
                  : waitMinutes;
              final finalWaterReminder=waterReminderMinutes==-1
                  ? (int.tryParse(customWaterReminder!.text)??0)
                  : waterReminderMinutes;
              final finalPrimary=ProfileGoalsStore.resolvePrimaryGoal(
                goals,
                preferred:primaryGoal??s.primaryGoal,
              );
              await ProfileGoalsStore.save(goals);
              if(!context.mounted)return;
              s.updateProfile(
                name:name!.text.trim().isEmpty?s.firstName:name!.text.trim(),
                weight:double.tryParse(weight!.text.replaceAll(',','.'))??s.currentWeight,
                target:double.tryParse(target!.text.replaceAll(',','.'))??s.targetWeight,
                calories:int.tryParse(calories!.text)??s.calorieTarget,
                protein:int.tryParse(protein!.text)??s.proteinTarget,
                waterTarget:int.tryParse(waterTarget!.text)??s.waterTarget,
                goal:finalPrimary,activity:activity,workoutDays:workoutDays,style:style,
                keepKosher:keepKosher,
                separateMeatDairy:keepKosher&&separateMeatDairy,
                waitMinutes:finalWait,
                dailyStartMinutes:dayStart.hour*60+dayStart.minute,
                waterReminderMinutes:finalWaterReminder,
              );
              Navigator.pop(context);
            },
            child:const Text('שמור שינויים'),
          ),
        ],
      ),
    );
  }

  Widget _f(TextEditingController c,String label,{bool number=false})=>
      Padding(
        padding:const EdgeInsets.only(bottom:12),
        child:TextField(
          controller:c,
          keyboardType:number
              ? const TextInputType.numberWithOptions(decimal:true)
              : TextInputType.text,
          decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),
        ),
      );
}
