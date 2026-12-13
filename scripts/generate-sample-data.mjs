// Writes fictional sample data to data/*.json with close dates relative to today,
// so "closing soon" and "overdue" always have something to show.
// Usage: node scripts/generate-sample-data.mjs
import { writeFileSync } from 'node:fs';

const day = (n) => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
const accounts = [
  { name: 'Northwind Logistics', industry: 'Transportation', type: 'Customer - Direct', city: 'Rotterdam', country: 'Netherlands', revenue: 48000000, staff: 420, domain: 'northwind.example.com',
    contacts: [['Maya', 'Jansen', 'Head of Operations'], ['Pieter', 'de Vries', 'IT Director']],
    opps: [['Northwind – fleet tracking rollout', 'Negotiation/Review', 120000, 12], ['Northwind – support renewal', 'Closed Won', 30000, -20]],
    cases: [['Tracking feed delayed by 2 hours', 'High']] },
  { name: 'Bluepeak Health', industry: 'Healthcare', type: 'Prospect', city: 'Austin', country: 'United States', revenue: 12500000, staff: 130, domain: 'bluepeak.example.com',
    contacts: [['Jordan', 'Lee', 'COO']],
    opps: [['Bluepeak – patient portal pilot', 'Qualification', 45000, 25]], cases: [] },
  { name: 'Lumen Retail Group', industry: 'Retail', type: 'Customer - Channel', city: 'Bengaluru', country: 'India', revenue: 86000000, staff: 2100, domain: 'lumenretail.example.com',
    contacts: [['Priya', 'Nair', 'VP Digital'], ['Arjun', 'Mehta', 'Procurement Lead']],
    opps: [['Lumen – loyalty platform', 'Proposal/Price Quote', 310000, 40], ['Lumen – store analytics add-on', 'Prospecting', 60000, -3]],
    cases: [['SSO login fails for store managers', 'Medium']] },
  { name: 'Orbit Analytics', industry: 'Technology', type: 'Prospect', city: 'Berlin', country: 'Germany', revenue: 7400000, staff: 65, domain: 'orbit.example.com',
    contacts: [['Lena', 'Vogel', 'Founder & CEO']],
    opps: [['Orbit – starter licence', 'Value Proposition', 18000, 7]], cases: [] },
  { name: 'Cedar & Co Finance', industry: 'Banking', type: 'Customer - Direct', city: 'London', country: 'United Kingdom', revenue: 230000000, staff: 900, domain: 'cedarco.example.com',
    contacts: [['Oliver', 'Grant', 'CTO'], ['Hannah', 'Price', 'Head of Compliance']],
    opps: [['Cedar – risk dashboard', 'Id. Decision Makers', 150000, 55]],
    cases: [['Request for SOC 2 report', 'Low']] },
];

const out = { Account: [], Contact: [], Opportunity: [], Case: [] };
accounts.forEach((a, i) => {
  const ref = `Acc${i}`;
  out.Account.push({ attributes: { type: 'Account', referenceId: ref }, Name: a.name, Industry: a.industry, Type: a.type,
    BillingCity: a.city, BillingCountry: a.country, AnnualRevenue: a.revenue, NumberOfEmployees: a.staff, Website: `https://${a.domain}` });
  a.contacts.forEach(([first, last, title], j) => out.Contact.push({ attributes: { type: 'Contact', referenceId: `Con${i}${j}` },
    FirstName: first, LastName: last, Title: title, Email: `${first}.${last.replace(/\s/g, '')}@${a.domain}`.toLowerCase(), AccountId: `@${ref}` }));
  a.opps.forEach(([name, stage, amount, days], j) => out.Opportunity.push({ attributes: { type: 'Opportunity', referenceId: `Opp${i}${j}` },
    Name: name, StageName: stage, Amount: amount, CloseDate: day(days), AccountId: `@${ref}` }));
  a.cases.forEach(([subject, priority], j) => out.Case.push({ attributes: { type: 'Case', referenceId: `Case${i}${j}` },
    Subject: subject, Priority: priority, Status: 'New', Origin: 'Web', AccountId: `@${ref}` }));
});

for (const [object, records] of Object.entries(out)) {
  writeFileSync(new URL(`../data/${object}.json`, import.meta.url), JSON.stringify({ records }, null, 2) + '\n');
}
const plan = Object.keys(out).map((s) => ({ sobject: s, saveRefs: true, resolveRefs: s !== 'Account', files: [`${s}.json`] }));
writeFileSync(new URL('../data/sample-data-plan.json', import.meta.url), JSON.stringify(plan, null, 2) + '\n');
console.log(Object.entries(out).map(([k, v]) => `${v.length} ${k}`).join(', '));
