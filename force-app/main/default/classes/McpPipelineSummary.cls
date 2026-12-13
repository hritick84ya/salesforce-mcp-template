/**
 * MCP tool get_pipeline_summary (read). Open pipeline the user can see, grouped by stage, plus
 * the deals closing soonest. Aggregates run in the database, not in the model's context.
 */
public with sharing class McpPipelineSummary {
    public class Request {
        @InvocableVariable(label='Only my deals' description='True for deals the signed-in user owns; false for every deal they can see. Default true.')
        public Boolean mineOnly;

        @InvocableVariable(label='Closing within days' description='Window for the "closing soon" list, 1 to 365. Default 30.')
        public Integer closingWithinDays;
    }

    public class Result {
        @InvocableVariable(label='OK' description='True when the summary was built.')
        public Boolean ok = false;

        @InvocableVariable(label='Summary' description='Pipeline by stage and the deals closing soon, as readable text.')
        public String summary;

        @InvocableVariable(label='Message' description='What happened and what to do next.')
        public String message;
    }

    @InvocableMethod(
        label='Get Pipeline Summary'
        description='Summarises open opportunities by stage with totals, and lists the deals closing soonest.'
    )
    public static List<Result> summarise(List<Request> requests) {
        List<Result> results = new List<Result>();
        for (Request req : requests) {
            results.add(summariseOne(req));
        }
        return results;
    }

    private static Result summariseOne(Request req) {
        Result r = new Result();
        Boolean mine = req.mineOnly != false;
        Integer days = req.closingWithinDays == null ? 30 : Math.max(1, Math.min(365, req.closingWithinDays));
        Id me = UserInfo.getUserId();
        Date until = Date.today().addDays(days);
        try {
            List<AggregateResult> stages = mine
                ? [SELECT StageName stage, COUNT(Id) n, SUM(Amount) total FROM Opportunity
                   WHERE IsClosed = false AND OwnerId = :me WITH USER_MODE GROUP BY StageName]
                : [SELECT StageName stage, COUNT(Id) n, SUM(Amount) total FROM Opportunity
                   WHERE IsClosed = false WITH USER_MODE GROUP BY StageName];
            List<Opportunity> soon = mine
                ? [SELECT Id, Name, Account.Name, StageName, Amount, CloseDate FROM Opportunity
                   WHERE IsClosed = false AND OwnerId = :me AND CloseDate <= :until WITH USER_MODE
                   ORDER BY CloseDate ASC LIMIT 10]
                : [SELECT Id, Name, Account.Name, StageName, Amount, CloseDate FROM Opportunity
                   WHERE IsClosed = false AND CloseDate <= :until WITH USER_MODE
                   ORDER BY CloseDate ASC LIMIT 10];

            List<String> out = new List<String>();
            out.add('# Open pipeline (' + (mine ? 'my deals' : 'all deals I can see') + ')');
            Integer deals = 0;
            Decimal value = 0;
            for (AggregateResult ar : stages) {
                Integer n = (Integer) ar.get('n');
                Decimal total = (Decimal) ar.get('total');
                deals += n;
                value += total == null ? 0 : total;
                out.add('- ' + ar.get('stage') + ': ' + n + ' deal(s), ' + McpToolSupport.money(total));
            }
            if (stages.isEmpty()) {
                out.add('- no open deals');
            }
            out.add('Total: ' + deals + ' deal(s), ' + McpToolSupport.money(value));

            out.add('\n## Closing in the next ' + days + ' days (overdue included)');
            for (Opportunity o : soon) {
                String overdue = o.CloseDate < Date.today() ? ' OVERDUE' : '';
                out.add('- ' + McpToolSupport.day(o.CloseDate) + overdue + ' | ' + o.Name + ' (' +
                    McpToolSupport.orDash(o.Account?.Name) + ') | ' + o.StageName + ' | ' +
                    McpToolSupport.money(o.Amount) + ' | Id ' + o.Id);
            }
            if (soon.isEmpty()) {
                out.add('- none');
            }
            r.ok = true;
            r.summary = McpToolSupport.clip(String.join(out, '\n'));
            r.message = deals == 0 && mine
                ? 'You own no open deals. Call again with mineOnly=false to see the whole pipeline you can access.'
                : 'Summary ready.';
        } catch (Exception e) {
            r.message = McpToolSupport.friendly(e);
        }
        return r;
    }
}
