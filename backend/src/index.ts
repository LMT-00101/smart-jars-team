import './config/load_env_file';
import { createApp } from './app';
import { env } from './config/env';

const app = createApp();
app.listen(env.PORT, () => {
  console.log(`Smart Jars API listening on port ${env.PORT}`);
});
