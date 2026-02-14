// /root/Lousin/LousinApp.exe/ecosystem.config.js
module.exports = {
  apps: [
    {
      name: "lousin-app",
      cwd: "/root/Lousin/DeployLousin/",
      script: "./start.sh",
      env_file: "/root/Lousin/DeployLousin/shared/.env.production",
      env: {
        NODE_ENV: "production"
      }
    }
  ]
};
