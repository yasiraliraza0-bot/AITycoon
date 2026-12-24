# AI Tycoon — Game Design Document

## 1. High concept
AI Tycoon is a 2D business and industry simulation. The player establishes a small AI startup in January 2014 and attempts to build a successful company across a rapidly changing technology industry. The player manages people, research, products, computing infrastructure, finances, customers, and strategy. Fictional competitors operate independently. The simulation is historically grounded but allows the future to diverge through player and competitor decisions.

## 2. Design pillars
1. Meaningful management: decisions have connected costs, risks, and rewards.
2. Historical grounding: major technology eras reflect real industry milestones.
3. Alternate history: the player is not forced to follow one predetermined path.
4. A living market: competitors, customers, suppliers, and investors respond to the industry.
5. Readable complexity: detailed systems are presented through dashboards, reports, and an interactive office.

## 3. Starting scenario
- Start date: January 2014.
- Company: new player-named AI startup.
- Starting capital: $100,000.
- Starting scale: small office and founding team.
- Initial research: foundational machine learning and neural-network work.
- Exact team size, salaries, office layout, and equipment remain balancing decisions.

## 4. Core gameplay loop
Review the company and industry; set priorities and allocate budget; hire and train staff; select research; allocate computing; develop and evaluate products; price, market, and release products; serve customers; respond to competitors; reinvest and expand.

## 5. Historical technology timeline
The timeline guides wider industry availability; it is not a rigid script requiring the player to discover technologies on exact historical dates.
- **2014–2016:** machine learning, neural networks, computer vision, early deep-learning applications.
- **2017:** transformer architecture becomes a major research direction following *Attention Is All You Need*.
- **2018–2019:** contextual language models and early generative pre-trained transformer systems.
- **2020–2021:** larger language models, scaling strategies, cloud AI services, enterprise adoption.
- **2022–2023:** broad generative-AI adoption and rapid text/image generation competition.
- **2024–2026:** multimodal systems, AI agents, enterprise integration, efficiency, infrastructure competition.
- **2027 onward:** fictional future technologies shaped by simulation outcomes.

Historical availability should use technology definitions and milestone events. Fictional gameplay scores must not be presented as real-world benchmarks.

## 6. Research
Branches: Machine Learning, Neural Networks, Natural Language Processing, Transformer Research, Computer Vision, Generative AI, Robotics, AI Infrastructure, and AI Safety/Reliability.

Projects can define prerequisites, cost, duration, staff expertise, computing requirements, difficulty, uncertainty, and possible outcomes. Outcomes include normal completion, improvement, partial progress, new opportunities, or breakthroughs. Researchers gain experience. Team composition, expertise, funding, equipment, and prior discoveries influence results.

## 7. Products
Markets: Language AI, Image Generation, Video Generation, Coding Assistants, Voice AI, and Enterprise AI.

Products have a category, architecture, capabilities, quality attributes, development team, computing allocation, cost, price, and support needs. Every model has its own editable computation graph: players add tokenizer, embedding, attention, MLP, normalization, memory, vision and tool-routing blocks, then connect output ports to input ports with wires. The graph must form an acyclic, fully connected path from Input to Output before training can begin. Component choices affect capability scores, quality and compute demand. Graphs are saved independently per product. Products can have versions and post-release improvements. Customers evaluate usefulness, reliability, speed, price, and support. Product stats are fictional game values, not real benchmark claims.

## 8. Employees and office
Roles: AI researcher, ML engineer, software developer, data scientist, infrastructure engineer, marketing, sales, finance, and administrator.

Employees have role-relevant skills, experience, salary, and efficiency. Training and project work can improve skills.

The interactive 2D office may include reception, general workspace, research lab, development room, server room, meeting room, and executive office. Capacity, furniture, desks, computers, and upgrades must connect to management systems. Dashboard and office state must remain synchronized.

## 9. Infrastructure
The company can purchase servers/workstations and components (CPUs, GPUs, RAM, storage, networking), rent cloud capacity, and later build data-center capacity. Infrastructure has purchase/rental and operating costs, capacity, and reliability. Suppliers and shortages can affect prices and availability.

## 10. Competitors and industry
Competitors are fictional companies inspired by broad industry archetypes, not exact copies of real companies. Archetypes include large platform firms, research-focused labs, open-source challengers, enterprise specialists, efficient low-cost developers, infrastructure suppliers, and startups.

Competitors have finances, employees, products, research, infrastructure, customers, reputation, and strategic preferences. They make decisions on scheduled ticks. Some internal information remains hidden unless revealed through events or relationships.

## 11. Markets and customers
Sectors include language, image, video, coding, voice, enterprise services, and infrastructure. Each has demand, growth, customer expectations, price sensitivity, competition, and operating costs. Customer groups may differ by region and use case. Contracts can provide recurring revenue but may require service levels and support.

## 12. Finance and funding
Track cash, revenue, salaries, research, infrastructure, marketing, support, taxes, loans, profit/loss, and valuation.

Funding paths may include founder capital, revenue, angel investment, venture capital, bank loans, partnerships, and acquisitions. Investors evaluate progress and may require equity. Terms and dilution must be clear before acceptance.

## 13. Regions
Broad regions may include North America, Europe, East Asia, South Asia, and other international markets. Differences in demand, costs, infrastructure, taxes, and regulation should use transparent gameplay modifiers, not stereotypes.

## 14. Events and news
The news feed reports historical milestones and generated events: new companies and products, breakthroughs, funding, partnerships, hardware supply changes, market shifts, regulation, customer wins/losses, mergers, acquisitions, and company failures. Events should have understandable causes where practical.

## 15. Time and simulation cadence
Proposed default: one game day takes about three real seconds at 1x. Include pause and faster speeds.
- Daily: cash flow, salaries, research progress, essential operations.
- Weekly: competitor decisions and operational reviews.
- Monthly: demand, customer changes, financial statements.
- Quarterly: industry trends and strategic summaries.
- Yearly: annual reports and timeline reviews.

These are initial targets and must be tuned through profiling.

## 16. Interface
Planned sections: Dashboard, Office, Research, Products, Market, Competitors, Employees, Infrastructure, Finance, World News, and Statistics. Use consistent navigation, readable charts, tooltips, and confirmation for consequential financial decisions.

## 17. Saves
Save date, random seed, player company, employees, research, products, infrastructure, finances, competitors, market state, and event history. Use versioned save data and validate loaded values.

## 18. Scope discipline
Build a playable vertical slice first: start a company, advance time, track finances, run one research project, and save/load. Add connected systems incrementally. This document describes planned design, not already implemented features.
