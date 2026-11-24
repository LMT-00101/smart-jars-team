/** Source of the current time; injectable so tests can move time forward. */
export type Clock = () => Date;

export const systemClock: Clock = () => new Date();
