export const inMemoryDb: {
  plans: Record<string, any>;
  dailyLogs: Record<string, any>;
  users: Record<string, any>;
  goals: Record<string, any[]>;
  categories: Record<string, any[]>;
} = {
  plans: {},
  dailyLogs: {},
  users: {},
  goals: {},
  categories: {},
};
