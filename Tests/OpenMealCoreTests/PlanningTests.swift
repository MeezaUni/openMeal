import XCTest
@testable import OpenMealCore

final class PlanningTests: XCTestCase {
    func testArchivedPlansDoNotScheduleMealsOrTasksButStandaloneTasksAndTimersRemain() throws {
        var state=StoreState()
        state.plans=[.init(id:"archived",name:"Old plan",startDate:"2026-12-01",endDate:"2026-12-07",archived:true)]
        state.settings.activePlanID="archived";state.settings.reminderCategories=["meal","prepare","timer"]
        state.meals=[.init(id:"old-meal",planID:"archived",recipeID:"r",name:"Old meal",date:"2026-12-01",time:"12:00")]
        state.tasks=[.init(id:"old-task",planID:"archived",title:"Old task",date:"2026-12-01",time:"11:00"),.init(id:"standalone",title:"Independent preparation",date:"2026-12-01",time:"11:00")]
        let now=try DateRules.instant(date:"2026-12-01",time:"08:00",timeZone:state.settings.timeZone)
        state.timers=[.init(id:"live-timer",title:"Cooking timer",duration:600,now:now)]
        for active: String? in ["archived",nil] {
            state.settings.activePlanID=active
            let reminders=try ReminderPlanner.schedule(state:state,now:now)
            XCTAssertFalse(reminders.contains{$0.id == "openmeal.meal.old-meal"})
            XCTAssertFalse(reminders.contains{$0.id == "openmeal.task.old-task"})
            XCTAssertTrue(reminders.contains{$0.id == "openmeal.task.standalone"})
            XCTAssertTrue(reminders.contains{$0.id == "openmeal.timer.live-timer"})
        }
    }
    func testJSONTimestampsPreserveSubsecondHistoryExactly() throws {
        struct Timestamp: Codable, Equatable { let date: Date }
        for offset in [817_833_600.1234567,817_833_600.9876543,-978_307_200.25] {
            let value=Timestamp(date:Date(timeIntervalSinceReferenceDate:offset))
            let data=try CoreJSON.encoder().encode(value)
            XCTAssertEqual(try CoreJSON.decoder().decode(Timestamp.self,from:data),value)
        }
    }
    func testGregorianDateAndZoneValidation() throws {
        XCTAssertThrowsError(try DateRules.validateDate("2026-02-30"))
        XCTAssertThrowsError(try DateRules.instant(date:"2026-12-01",time:"25:00",timeZone:"Asia/Kolkata"))
        XCTAssertThrowsError(try DateRules.instant(date:"2026-12-01",time:"08:30",timeZone:"Not/AZone"))
        let d=try DateRules.instant(date:"2026-12-01",time:"08:30",timeZone:"Asia/Kolkata")
        XCTAssertEqual(d.timeIntervalSince1970,1796094000)
        XCTAssertEqual(DateRules.dateString(d,timeZone:"Asia/Kolkata"),"2026-12-01")
    }
    func testDSTGapRejectedAndRepeatedTimeUsesEarlierInstant() throws {
        XCTAssertThrowsError(try DateRules.instant(date:"2026-03-08",time:"02:30",timeZone:"America/New_York"))
        let d=try DateRules.instant(date:"2026-11-01",time:"01:30",timeZone:"America/New_York")
        XCTAssertEqual(d.timeIntervalSince1970,1793511000)
    }
    func testTimerDeadlineSurvivesPauseBackgroundAndRoundTrip() throws {
        let start=Date(timeIntervalSince1970:1000)
        var timer=CookingTimer(title:"Air fryer",duration:120,now:start)
        XCTAssertEqual(timer.remaining(at:start.addingTimeInterval(70)),50)
        timer.pause(at:start.addingTimeInterval(70))
        XCTAssertEqual(timer.remaining(at:start.addingTimeInterval(200)),50)
        timer.resume(at:start.addingTimeInterval(200))
        let restored=try CoreJSON.decoder().decode(CookingTimer.self,from:CoreJSON.encoder().encode(timer))
        XCTAssertEqual(restored.remaining(at:start.addingTimeInterval(240)),10)
        XCTAssertEqual(restored.remaining(at:start.addingTimeInterval(260)),0)
        timer.cancel(); XCTAssertEqual(timer.remaining(at:start),0)
    }
    func testReminderRollingLimitStableIDsAndNoMealAutoCompletion() throws {
        var s=StoreState(); s.settings.reminderCategories=["meal"]
        s.settings.quietStartHour=0; s.settings.quietEndHour=0
        let now=try DateRules.instant(date:"2026-12-01",time:"00:00",timeZone:"Asia/Kolkata")
        s.meals=(0..<80).map{n in ScheduledMeal(id:"m\(n)",planID:"p",recipeID:"r",name:"Meal",date:"2026-12-02",time:"08:30")}
        let before=s
        let a=try ReminderPlanner.schedule(state:s,now:now)
        XCTAssertEqual(a.count,60)
        XCTAssertEqual(Set(a.map(\.id)).count,60)
        XCTAssertEqual(a,try ReminderPlanner.schedule(state:s,now:now))
        XCTAssertEqual(s,before)
    }
    func testQuietHoursAndCompletedTasksAndConsumedMealsDoNotRemind() throws {
        var s=StoreState(); s.settings.reminderCategories=["meal","defrost"]
        let now=try DateRules.instant(date:"2026-12-01",time:"00:00",timeZone:"Asia/Kolkata")
        s.meals=[ScheduledMeal(planID:"p",recipeID:"r",name:"Late",date:"2026-12-01",time:"23:00"),ScheduledMeal(planID:"p",recipeID:"r",name:"Done",date:"2026-12-01",time:"12:00",status:.consumed)]
        s.tasks=[PreparationTask(title:"Defrost",kind:"defrost",date:"2026-12-01",time:"12:00",completed:true)]
        XCTAssertTrue(try ReminderPlanner.schedule(state:s,now:now).isEmpty)
    }
    func testCookingTimersReserveCapacityAndIgnoreQuietHoursButRespectCategoryAndPause() throws {
        var s=StoreState(); s.settings.reminderCategories=["meal","timer"]
        let now=try DateRules.instant(date:"2026-12-01",time:"21:55",timeZone:"Asia/Kolkata")
        s.meals=[ScheduledMeal(planID:"p",recipeID:"r",name:"Dinner",date:"2026-12-01",time:"22:10")]
        s.timers=[CookingTimer(id:"active",title:"Food timer",duration:600,now:now)]
        var paused=CookingTimer(id:"paused",title:"Paused",duration:50,now:now); paused.pause(at:now);s.timers.append(paused)
        let planned=try ReminderPlanner.schedule(state:s,now:now,limit:1)
        XCTAssertEqual(planned.count,1); XCTAssertEqual(planned.first?.category,"timer")
        XCTAssertEqual(planned.first?.id,"openmeal.timer.active")
        s.settings.reminderCategories=["meal"]
        XCTAssertFalse(try ReminderPlanner.schedule(state:s,now:now).contains{$0.category=="timer"})
    }
    func testShoppingUsesPreparedPortionsOnlyOnceAcrossTwoMeals() throws {
        var s=StoreState()
        s.ingredients=[IngredientDefinition(id:"chicken",name:"Chicken")]
        let line=RecipeIngredient(ingredientID:"chicken",quantity:200)
        let recipe=Recipe(id:"r",name:"Chicken",ingredients:[line])
        s.recipes=[recipe]
        s.batches=[PreparedBatch(name:"Cooked",recipeSnapshot:recipe,actualIngredients:[line],originalPortions:1,remainingPortions:1)]
        let meals=(0..<2).map{ScheduledMeal(id:"m\($0)",planID:"p",recipeID:"r",name:"Chicken",date:"2026-12-01",time:"12:00")}
        let need=try PlanningEngine.shoppingNeeds(state:s,meals:meals)
        XCTAssertEqual(need.count,1); XCTAssertEqual(need[0].required,200); XCTAssertEqual(need[0].shortage,200)
    }
    func testShoppingUnknownStockDoesNotBecomeZeroAndForecastDoesNotMutate() throws {
        var s=StoreState(); s.ingredients=[IngredientDefinition(id:"x",name:"Onion")]
        s.recipes=[Recipe(id:"r",name:"Dish",ingredients:[RecipeIngredient(ingredientID:"x",quantity:100)])]
        s.lots=[InventoryLot(ingredientID:"x",confidence:.unknown)]
        let before=s
        let needs=try PlanningEngine.shoppingNeeds(state:s,meals:[ScheduledMeal(planID:"p",recipeID:"r",name:"Dish",date:"2026-12-02",time:"12:00")])
        XCTAssertEqual(needs[0].shortage,100); XCTAssertFalse(needs[0].warnings.isEmpty); XCTAssertEqual(s,before)
    }
    func testStatisticsKeepPlannedSeparateFromConsumedAndOmitMissingDays() throws {
        var s=StoreState()
        s.ingredients=[IngredientDefinition(id:"x",name:"Food",nutrition:.init(calories:100,protein:23,carbohydrates:0,fat:1),source:"Test fixture, not a food database")]
        s.recipes=[Recipe(id:"r",name:"Dish",ingredients:[RecipeIngredient(ingredientID:"x",quantity:200)])]
        s.meals=[ScheduledMeal(planID:"p",recipeID:"r",name:"Dish",date:"2026-12-01",time:"12:00")]
        let ts=try DateRules.instant(date:"2026-12-01",time:"13:00",timeZone:"Asia/Kolkata")
        s.consumptions=[ConsumptionLog(operationID:"outside",timestamp:ts,name:"Snack",nutrition:.init(values:.init(calories:80)),external:true)]
        let days=try StatisticsEngine.dailyNutrition(state:s,from:"2026-12-01",through:"2026-12-03",timeZone:"Asia/Kolkata")
        XCTAssertEqual(days.count,1)
        XCTAssertEqual(days[0].planned.values.calories,200)
        XCTAssertEqual(days[0].consumed.values.calories,80)
        XCTAssertNil(days[0].consumed.values.protein)
    }
}
